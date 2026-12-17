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

run "resource_logs_off" {
  command = plan

  assert {
    condition     = length(module.key_vault_logs) + length(module.storage_blob_logs) + length(module.storage_file_logs) == 0
    error_message = "Key Vault or Storage logs are on by default."
  }
  assert {
    condition     = length(azurerm_role_definition.resource_policy) == 0
    error_message = "A resource-log policy role is created without Key Vault or Storage logs."
  }
}

run "key_vault_tenant" {
  command = plan

  variables {
    key_vault_logs = true
  }

  assert {
    condition     = keys(module.key_vault_logs) == ["7e7e0000-0000-4000-8000-000000000001/main"]
    error_message = "The Key Vault policy is not assigned once, at the tenant root group."
  }
  assert {
    condition     = local.policy_targets["7e7e0000-0000-4000-8000-000000000001/main"].management_group_id == "/providers/Microsoft.Management/managementGroups/7e7e0000-0000-4000-8000-000000000001"
    error_message = "The Key Vault policy is not at the tenant root group."
  }
  assert {
    condition     = keys(azurerm_role_definition.resource_policy) == ["/providers/Microsoft.Management/managementGroups/7e7e0000-0000-4000-8000-000000000001"]
    error_message = "The policy's custom role is not at the tenant root group."
  }
  assert {
    condition     = keys(azapi_resource_action.remediation) == ["key_vault/main/aaaaaaaa-0000-4000-8000-000000000001", "key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "Existing Key Vaults are not remediated in every subscription."
  }
  assert {
    condition = alltrue([
      azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].type == "Microsoft.PolicyInsights/remediations@2021-10-01",
      azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.PolicyInsights/remediations/remediate-kv-diag-main-ab12-2beb12f4",
      azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].method == "PUT",
      azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].when == "apply",
      azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].body.properties.resourceDiscoveryMode == "ReEvaluateCompliance",
    ])
    error_message = "Key Vaults are not remediated once, by a remediation that first re-evaluates them."
  }
  assert {
    condition     = azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].body.properties.policyAssignmentId == module.key_vault_logs["7e7e0000-0000-4000-8000-000000000001/main"].remediations["aaaaaaaa-0000-4000-8000-000000000002"].policy_assignment_id
    error_message = "Key Vaults are remediated against another assignment."
  }
  assert {
    condition     = length(module.storage_blob_logs) == 0 && length(module.storage_file_logs) == 0
    error_message = "Storage logs are sent without being asked for."
  }
}

run "key_vault_to_own_hub" {
  command = plan

  variables {
    realtime       = "own"
    key_vault_logs = true
    own_hub = {
      namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name         = "corp-events"
    }
  }

  assert {
    condition     = keys(module.key_vault_logs) == ["7e7e0000-0000-4000-8000-000000000001/main"] && module.hub["main"].eventhub_authorization_rule_id == "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp/authorizationRules/RootManageSharedAccessKey"
    error_message = "Key Vault logs do not go to the own Event Hub."
  }
  assert {
    condition     = contains(azurerm_role_definition.list_keys[0].assignable_scopes, "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub")
    error_message = "The list keys role cannot be assigned on the own Event Hub."
  }
}

run "key_vault_skips_excluded_subscriptions" {
  command = plan

  variables {
    excluded_subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000002"]
    key_vault_logs            = true
  }

  assert {
    condition     = keys(azapi_resource_action.remediation) == ["key_vault/main/aaaaaaaa-0000-4000-8000-000000000001"]
    error_message = "An excluded subscription's Key Vaults are remediated."
  }
}

run "all_resource_logs_groups_and_regions" {
  command = plan

  variables {
    scope                = "management_groups"
    management_group_ids = ["mg-platform", "mg-workloads"]
    regions              = { westeu = { location = "westeurope" } }
    key_vault_logs       = true
    storage_blob_logs    = true
    storage_file_logs    = true
  }

  override_resource {
    target          = azurerm_role_definition.resource_policy["/providers/Microsoft.Management/managementGroups/mg-workloads"]
    override_during = plan
    values          = { role_definition_id = "5e5e0000-0000-4000-8000-000000000002" }
  }

  assert {
    condition     = keys(module.key_vault_logs) == ["mg-platform/main", "mg-platform/westeu", "mg-workloads/main", "mg-workloads/westeu"]
    error_message = "The Key Vault policy is not assigned per group and region."
  }
  assert {
    condition     = keys(module.storage_blob_logs) == keys(module.key_vault_logs) && keys(module.storage_file_logs) == keys(module.key_vault_logs)
    error_message = "The Storage policies are not assigned per group and region."
  }
  assert {
    condition     = local.policy_targets["mg-workloads/westeu"].region_key == "westeu" && local.policy_targets["mg-workloads/westeu"].management_group_id == "/providers/Microsoft.Management/managementGroups/mg-workloads"
    error_message = "A region's policy does not send to its region at its group."
  }
  assert {
    condition     = local.list_keys_hubs == ["main", "westeu"] && length(azurerm_role_definition.list_keys) == 1
    error_message = "The policies cannot be granted every region's Event Hub keys."
  }
  assert {
    condition     = length(azapi_resource_action.remediation) == 12 && azapi_resource_action.remediation["storage_file/westeu/aaaaaaaa-0000-4000-8000-000000000002"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.PolicyInsights/remediations/remediate-sa-file-westeu-ab12-0c9df7d0"
    error_message = "Each policy is not remediated once per subscription and region."
  }
  assert {
    condition     = keys(azurerm_role_definition.resource_policy) == ["/providers/Microsoft.Management/managementGroups/mg-platform", "/providers/Microsoft.Management/managementGroups/mg-workloads"]
    error_message = "The resource-log policies do not share one role per group, across policies and regions."
  }
  assert {
    condition = alltrue([
      azurerm_role_definition.resource_policy["/providers/Microsoft.Management/managementGroups/mg-workloads"].name == "Stream Security resource-log policy ab12 mg-workloads",
      azurerm_role_definition.resource_policy["/providers/Microsoft.Management/managementGroups/mg-workloads"].scope == "/providers/Microsoft.Management/managementGroups/mg-workloads",
      azurerm_role_definition.resource_policy["/providers/Microsoft.Management/managementGroups/mg-workloads"].assignable_scopes == tolist(["/providers/Microsoft.Management/managementGroups/mg-workloads"]),
    ])
    error_message = "A group's resource-log policy role is not named after the group and scoped to it."
  }
  assert {
    condition = alltrue([
      for role in values(azurerm_role_definition.resource_policy) : role.permissions[0].actions == tolist([
        "Microsoft.Insights/diagnosticSettings/read",
        "Microsoft.Insights/diagnosticSettings/write",
        "Microsoft.Insights/register/action",
        "Microsoft.Resources/deployments/read",
        "Microsoft.Resources/deployments/write",
        "Microsoft.Resources/deployments/validate/action",
        "Microsoft.Resources/deployments/operationstatuses/read",
      ]) && role.permissions[0].actions == tolist(one(one([for resource in jsondecode(file("modules/activity-logs/policy.json")).resources : resource.properties if resource.type == "Microsoft.Authorization/roleDefinitions"]).permissions).actions)
    ])
    error_message = "A resource-log policy role does not have exactly the seven actions of the activity-log policy role in policy.json."
  }
  assert {
    condition     = local.resource_policy_role_ids["/providers/Microsoft.Management/managementGroups/mg-workloads"] == "/providers/Microsoft.Authorization/roleDefinitions/5e5e0000-0000-4000-8000-000000000002"
    error_message = "The policies at a group are not handed that group's role."
  }
}

run "region_location_change" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001"]
    regions          = { westeu = { location = "northeurope" } }
    key_vault_logs   = true
  }

  assert {
    condition     = azapi_resource_action.remediation["key_vault/westeu/aaaaaaaa-0000-4000-8000-000000000001"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.PolicyInsights/remediations/remediate-kv-diag-westeu-ab12-be24d5f6"
    error_message = "Moving a region to another location does not remediate again, so resources in the new location get no setting."
  }
}

run "key_vault_subscriptions" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["AAAAAAAA-0000-4000-8000-000000000001"]
    regions          = { westeu = { location = "westeurope" } }
    key_vault_logs   = true
  }

  override_resource {
    target          = azurerm_role_definition.resource_policy["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001"]
    override_during = plan
    values          = { role_definition_id = "5e5e0000-0000-4000-8000-000000000001" }
  }

  assert {
    condition     = keys(module.key_vault_logs) == ["main", "westeu"]
    error_message = "The Key Vault policy is not set up once per region."
  }
  assert {
    condition     = keys(azapi_resource_action.remediation) == ["key_vault/main/aaaaaaaa-0000-4000-8000-000000000001", "key_vault/westeu/aaaaaaaa-0000-4000-8000-000000000001"] && azapi_resource_action.remediation["key_vault/westeu/aaaaaaaa-0000-4000-8000-000000000001"].body.properties.policyAssignmentId == module.key_vault_logs["westeu"].remediations["aaaaaaaa-0000-4000-8000-000000000001"].policy_assignment_id
    error_message = "The subscription's Key Vaults are not remediated once per region, against that region's assignment."
  }
  assert {
    condition     = local.policy_targets["main"].management_group_id == null && local.policy_targets["main"].subscriptions == ["aaaaaaaa-0000-4000-8000-000000000001"]
    error_message = "The Key Vault policy is not assigned in the azurerm provider's subscription."
  }
  assert {
    condition = alltrue([
      keys(azurerm_role_definition.resource_policy) == ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001"],
      azurerm_role_definition.resource_policy["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001"].name == "Stream Security resource-log policy ab12 aaaaaaaa-0000-4000-8000-000000000001",
      azurerm_role_definition.resource_policy["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001"].scope == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001",
      azurerm_role_definition.resource_policy["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001"].assignable_scopes == tolist(["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001"]),
      azurerm_role_definition.resource_policy["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001"].permissions[0].actions == tolist(one(one([for resource in jsondecode(file("modules/activity-logs/policy.json")).resources : resource.properties if resource.type == "Microsoft.Authorization/roleDefinitions"]).permissions).actions),
    ])
    error_message = "The subscription's policies do not share one role at the subscription."
  }
  assert {
    condition     = local.resource_policy_role_ids["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001"] == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/5e5e0000-0000-4000-8000-000000000001"
    error_message = "The policies in a subscription are not handed that subscription's role."
  }
}

run "flow_logs" {
  command = plan

  variables {
    flow_logs = { storage_account_name = "stflowlogseus", storage_account_resource_group_name = "rg-network" }
    regions = {
      westeu = {
        location  = "westeurope"
        flow_logs = { storage_account_name = "stflowlogsweu", storage_account_resource_group_name = "rg-network-weu", network_traffic_container_name = "insights-logs-custom" }
      }
      ne = { location = "northeurope" }
    }
  }

  assert {
    condition     = tolist(keys(module.flow_logs)) == tolist(["main", "westeu"])
    error_message = "Each region's flow logs do not get a collector."
  }
  assert {
    condition     = local.flow_logs["main"].network_traffic_container_name == "insights-logs-flowlogflowevent" && local.flow_logs["westeu"].network_traffic_container_name == "insights-logs-custom"
    error_message = "The flow-log container is not the default, or a region's own container is not passed."
  }
}

run "flow_logs_without_realtime" {
  command = plan

  variables {
    realtime  = "off"
    flow_logs = { storage_account_name = "stflowlogseus", storage_account_resource_group_name = "rg-network" }
  }

  assert {
    condition     = tolist(keys(module.flow_logs)) == tolist(["main"]) && length(module.hub) == 0
    error_message = "Flow logs need no Event Hub."
  }
  assert {
    condition     = streamsec_azure_connection.this.collector == true
    error_message = "The flow logs collector is not reported."
  }
}
