mock_provider "azurerm" {
  source          = "./tests/mocks/azurerm"
  override_during = plan
}
mock_provider "azuread" {
  source          = "./tests/mocks/azuread"
  override_during = plan
}
mock_provider "azapi" {
  override_during = plan
}
mock_provider "streamsec" {
  source          = "./tests/mocks/streamsec"
  override_during = plan
}
mock_provider "time" {
  override_during = plan
}

variables {
  display_name = "Contoso"
  location     = "eastus"
}

run "stream" {
  command = plan

  assert {
    condition     = streamsec_azure_connection.this.realtime == "stream" && streamsec_azure_connection.this.own_hub == null && streamsec_azure_connection.this.collector == true
    error_message = "By default activity logs stream to Stream Security's Event Hub and collector."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.realtime == "stream" && streamsec_azure_connection_ack.this.own_hub == null
    error_message = "The acknowledgement does not confirm streaming."
  }
  assert {
    condition     = keys(module.hub) == ["main"] && module.hub["main"].eventhub_name == "lightlytics-cloud-events"
    error_message = "Stream Security's Event Hub is not created in location."
  }
  assert {
    condition     = azurerm_resource_group.this[0].name == "streamsec-ab12" && azurerm_resource_group.this[0].location == "eastus"
    error_message = "The resource group is not streamsec-<short_id> in location."
  }
  assert {
    condition     = azurerm_resource_group.this[0].tags["streamsec-connection"] == "ab12" && local.hub_tags["main"]["streamsec-connection"] == "ab12"
    error_message = "The main Event Hub is not tagged with the connection Stream Security looks it up by."
  }
  assert {
    condition     = length(module.activity_logs) == 1
    error_message = "Activity logs are not sent."
  }
  assert {
    condition     = tolist(azurerm_role_definition.list_keys[0].assignable_scopes) == tolist(["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12"])
    error_message = "The activity logs policy cannot be granted the keys of the Event Hub."
  }
  assert {
    condition     = tolist(azurerm_role_definition.list_keys[0].permissions[0].actions) == tolist(["Microsoft.EventHub/namespaces/authorizationRules/listkeys/action"])
    error_message = "The policies' custom role does more than list Event Hub keys."
  }
}

run "own" {
  command = plan

  variables {
    realtime = "own"
    own_hub = {
      namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name         = "corp-events"
    }
  }

  assert {
    condition     = streamsec_azure_connection.this.own_hub == { namespace = "evhns-corp", name = "corp-events" }
    error_message = "The connection does not name the own Event Hub."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.realtime == "own" && streamsec_azure_connection_ack.this.own_hub == { namespace = "evhns-corp", name = "corp-events" }
    error_message = "The acknowledgement does not name the own Event Hub."
  }
  assert {
    condition     = streamsec_azure_connection.this.collector == true && keys(module.hub) == ["main"]
    error_message = "The collector does not read the own Event Hub."
  }
  assert {
    condition     = module.hub["main"].eventhub_name == "corp-events" && module.hub["main"].eventhub_authorization_rule_id == "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp/authorizationRules/RootManageSharedAccessKey"
    error_message = "Settings do not send to the own Event Hub with its RootManageSharedAccessKey rule."
  }
  assert {
    condition     = length(module.activity_logs) == 0 && keys(module.report_back.deployments) == ["install/7e7e0000-0000-4000-8000-000000000001"]
    error_message = "With an own Event Hub, activity logs are the owner's to send, and no policy record is written."
  }
  assert {
    condition = alltrue([
      module.report_back.deployments["install/7e7e0000-0000-4000-8000-000000000001"].parameters.ownHubNamespaceId == "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp",
      module.report_back.deployments["install/7e7e0000-0000-4000-8000-000000000001"].parameters.ownHubName == "corp-events",
    ])
    error_message = "The install record does not name the own Event Hub."
  }
  assert {
    condition     = length(azurerm_role_definition.list_keys) == 0
    error_message = "Without policies there is no list keys role."
  }
}

run "own_with_authorization_rule" {
  command = plan

  variables {
    realtime = "own"
    own_hub = {
      namespace_id          = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name                  = "corp-events"
      authorization_rule_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp/authorizationRules/diagnostics"
    }
  }

  assert {
    condition     = module.hub["main"].eventhub_authorization_rule_id == "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp/authorizationRules/diagnostics"
    error_message = "Settings do not send with the given authorization rule."
  }
}

run "off" {
  command = plan

  variables {
    realtime = "off"
  }

  assert {
    condition     = streamsec_azure_connection.this.realtime == "off" && streamsec_azure_connection.this.collector == false
    error_message = "With realtime off there is no collector."
  }
  assert {
    condition     = length(module.hub) == 0 && length(azurerm_resource_group.this) == 0
    error_message = "With realtime off no Event Hub is created."
  }
  assert {
    condition     = length(module.activity_logs) == 0 && length(azurerm_role_definition.list_keys) == 0
    error_message = "With realtime off no activity logs are sent."
  }
}

run "regions" {
  command = plan

  variables {
    regions = {
      westeu = { location = "West Europe" }
      ne = {
        location = "northeurope"
        own_hub = {
          namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp-ne"
          name         = "corp-events-ne"
        }
      }
    }
  }

  assert {
    condition     = keys(module.hub) == ["main", "ne", "westeu"]
    error_message = "Each region does not get an Event Hub and collector."
  }
  assert {
    condition     = local.locations == { main = "eastus", ne = "northeurope", westeu = "westeurope" }
    error_message = "A region's location is not in the canonical form Azure Policy compares resource locations with."
  }
  assert {
    condition     = !contains(keys(local.hub_tags["westeu"]), "streamsec-connection") && local.hub_tags["main"]["streamsec-connection"] == "ab12"
    error_message = "Only the main Event Hub may carry the connection tag: Stream Security refuses more than one."
  }
  assert {
    condition     = length(distinct(values(local.name_suffixes))) == 3 && alltrue([for suffix in values(local.name_suffixes) : length(suffix) == 13])
    error_message = "Region resource names are not unique."
  }
  assert {
    condition     = module.hub["ne"].eventhub_name == "corp-events-ne" && module.hub["westeu"].eventhub_name == "lightlytics-cloud-events"
    error_message = "A region does not use its own Event Hub when given one."
  }
  assert {
    condition     = length(module.activity_logs) == 1
    error_message = "Activity logs are sent once, to the main Event Hub."
  }
}

run "regions_without_realtime" {
  command = plan

  variables {
    realtime = "off"
    regions  = { westeu = { location = "westeurope" } }
  }

  assert {
    condition     = keys(module.hub) == ["westeu"] && length(azurerm_resource_group.this) == 1
    error_message = "A region's Event Hub is not created without realtime events."
  }
  assert {
    condition     = streamsec_azure_connection.this.collector == true
    error_message = "A region's collector is not reported."
  }
}

run "region_in_location_without_main_hub" {
  command = plan

  variables {
    realtime = "off"
    regions  = { east = { location = "East US" } }
  }

  assert {
    condition     = keys(module.hub) == ["east"] && azurerm_resource_group.this[0].location == "eastus"
    error_message = "Without the main Event Hub, a region in location is refused."
  }
}

run "records_redeploy_on_settings" {
  command = plan

  variables {
    entra_logs = { categories = ["RiskyUsers"] }
  }

  assert {
    condition = jsondecode(module.report_back.deployments["install/7e7e0000-0000-4000-8000-000000000001"].parameters.settings) == {
      realtime = "stream"
      own_hub  = null
      entra    = { categories = ["AuditLogs", "SignInLogs", "RiskyUsers"], from_own_hub = false }
    }
    error_message = "The install records are not redeployed when realtime, own_hub or entra change."
  }
}

run "user_connection_tag_stays_off_regions" {
  command = plan

  variables {
    tags = { "Streamsec-Connection" = "spoofed", team = "security" }
    regions = {
      westeu = {
        location  = "westeurope"
        flow_logs = { storage_account_name = "stflowlogsweu", storage_account_resource_group_name = "rg-network-weu" }
      }
    }
  }

  assert {
    condition     = local.hub_tags["westeu"] == tomap({ team = "security" }) && tomap(local.user_tags) == tomap({ team = "security" })
    error_message = "A user's streamsec-connection tag reaches a regional Event Hub or collector."
  }
  assert {
    condition     = local.hub_tags["main"] == tomap({ team = "security", "streamsec-connection" = "ab12" }) && azurerm_resource_group.this[0].tags == tomap({ team = "security", "streamsec-connection" = "ab12" })
    error_message = "The main Event Hub's streamsec-connection tag is not the connection's own."
  }
}
