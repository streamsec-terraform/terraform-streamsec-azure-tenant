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

run "tenant_scope" {
  command = plan

  assert {
    condition     = streamsec_azure_connection.this.scope == "tenant" && streamsec_azure_connection.this.tenant_id == "7e7e0000-0000-4000-8000-000000000001"
    error_message = "The connection is not a tenant connection for the signed-in tenant."
  }
  assert {
    condition     = streamsec_azure_connection.this.subscription_ids == null
    error_message = "A tenant connection lists no subscriptions."
  }
  assert {
    condition     = local.scope_ids == ["/providers/Microsoft.Management/managementGroups/7e7e0000-0000-4000-8000-000000000001"]
    error_message = "Reader is not granted at the tenant root management group."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.management_groups == toset(["7e7e0000-0000-4000-8000-000000000001"])
    error_message = "The acknowledgement does not name the tenant root group."
  }
  assert {
    condition     = length(streamsec_azure_connection_ack.this.excluded_subscription_ids) == 0 && streamsec_azure_connection_ack.this.auto_onboard == true
    error_message = "By default every subscription is read and new ones are onboarded."
  }
  assert {
    condition     = keys(module.report_back.deployments) == ["install/7e7e0000-0000-4000-8000-000000000001", "policy/7e7e0000-0000-4000-8000-000000000001"]
    error_message = "A tenant connection writes its install and policy records, at the tenant root group."
  }
  assert {
    condition     = module.report_back.deployments["policy/7e7e0000-0000-4000-8000-000000000001"].name == "streamsec-ab12-policy" && module.report_back.deployments["policy/7e7e0000-0000-4000-8000-000000000001"].scope_id == "/providers/Microsoft.Management/managementGroups/7e7e0000-0000-4000-8000-000000000001"
    error_message = "The policy record is not named streamsec-<short_id>-policy at the tenant root group."
  }
  assert {
    condition = alltrue([
      module.report_back.deployments["install/7e7e0000-0000-4000-8000-000000000001"].name == "streamsec-ab12",
      module.report_back.deployments["install/7e7e0000-0000-4000-8000-000000000001"].scope_id == "/providers/Microsoft.Management/managementGroups/7e7e0000-0000-4000-8000-000000000001",
      keys(local.records["install/7e7e0000-0000-4000-8000-000000000001"].parameters) == ["settings"],
    ])
    error_message = "The install record is not named streamsec-<short_id> at the tenant root group."
  }
  assert {
    condition     = module.report_back.deployments["install/7e7e0000-0000-4000-8000-000000000001"].parameters.templateVersion == "2.0.0" && jsondecode(module.report_back.deployments["install/7e7e0000-0000-4000-8000-000000000001"].parameters.settings).realtime == "stream"
    error_message = "The install record does not carry the template version and the settings."
  }
  assert {
    condition     = local.subscriptions_by_group == { "7e7e0000-0000-4000-8000-000000000001" = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"] }
    error_message = "The activity logs policy does not remediate every subscription under the tenant root group."
  }
  assert {
    condition     = length(module.activity_logs) == 1 && length(azurerm_role_definition.list_keys) == 1
    error_message = "The activity logs policy cannot point settings at the Event Hub."
  }
}

run "tenant_scope_with_exclusions" {
  command = plan

  variables {
    excluded_subscription_ids = ["AAAAAAAA-0000-4000-8000-000000000002"]
    auto_onboard              = false
  }

  assert {
    condition     = streamsec_azure_connection_ack.this.excluded_subscription_ids == toset(["aaaaaaaa-0000-4000-8000-000000000002"])
    error_message = "Excluded subscriptions do not reach Stream Security in lower case."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.auto_onboard == false
    error_message = "auto_onboard does not reach Stream Security."
  }
}

run "management_groups_scope" {
  command = plan

  variables {
    scope                = "management_groups"
    management_group_ids = ["mg-platform", "mg-workloads"]
    key_vault_logs       = true
  }

  override_data {
    target = data.azurerm_management_group.this["mg-platform"]
    values = {
      all_subscription_ids = ["/subscriptions/AAAAAAAA-0000-4000-8000-000000000001", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"]
    }
  }
  override_data {
    target = data.azurerm_management_group.this["mg-workloads"]
    values = {
      all_subscription_ids = ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000003", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000004"]
    }
  }

  assert {
    condition     = streamsec_azure_connection.this.scope == "management_groups" && streamsec_azure_connection.this.subscription_ids == null
    error_message = "The connection is not a management groups connection."
  }
  assert {
    condition = local.scope_ids == [
      "/providers/Microsoft.Management/managementGroups/mg-platform",
      "/providers/Microsoft.Management/managementGroups/mg-workloads",
    ]
    error_message = "Reader is not granted at each listed management group."
  }
  assert {
    condition     = streamsec_azure_connection_ack.this.management_groups == toset(["mg-platform", "mg-workloads"])
    error_message = "The acknowledgement does not name both groups."
  }
  assert {
    condition     = keys(module.report_back.deployments) == ["install/mg-platform", "install/mg-workloads", "policy/mg-platform", "policy/mg-workloads"]
    error_message = "A management groups connection writes an install and a policy record per group."
  }
  assert {
    condition     = module.report_back.deployments["install/mg-workloads"].scope_id == "/providers/Microsoft.Management/managementGroups/mg-workloads" && module.report_back.deployments["install/mg-workloads"].name == "streamsec-ab12"
    error_message = "The second group's install record is misplaced."
  }
  assert {
    condition     = alltrue([for key in ["install/mg-platform", "install/mg-workloads"] : module.report_back.deployments[key].parameters.templateVersion == "2.0.0"])
    error_message = "A group's install record does not carry the template version."
  }
  assert {
    condition     = keys(module.activity_logs[0].not_scopes) == ["mg-platform", "mg-workloads"]
    error_message = "The activity logs policy is not assigned at each group."
  }
  assert {
    condition = keys(azapi_resource_action.remediation) == [
      "key_vault/main/aaaaaaaa-0000-4000-8000-000000000001",
      "key_vault/main/aaaaaaaa-0000-4000-8000-000000000002",
      "key_vault/main/aaaaaaaa-0000-4000-8000-000000000003",
    ]
    error_message = "A subscription under both groups is remediated twice, one is missed, or a disabled one is remediated."
  }
}

run "management_groups_scope_with_exclusions" {
  command = plan

  variables {
    scope                     = "management_groups"
    management_group_ids      = ["mg-platform", "mg-workloads"]
    excluded_subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000002", "aaaaaaaa-0000-4000-8000-000000000004"]
  }

  override_data {
    target = data.azurerm_management_group.this["mg-platform"]
    values = {
      all_subscription_ids = ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"]
    }
  }
  override_data {
    target = data.azurerm_management_group.this["mg-workloads"]
    values = {
      all_subscription_ids = ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000003", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000004"]
    }
  }

  assert {
    condition     = module.activity_logs[0].not_scopes["mg-platform"] == tolist(["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"]) && module.activity_logs[0].not_scopes["mg-workloads"] == tolist(["/subscriptions/aaaaaaaa-0000-4000-8000-000000000004"])
    error_message = "A group's assignment leaves out a subscription under another group, which Azure refuses, or misses a disabled one under it."
  }
  assert {
    condition     = module.activity_logs[0].remediated_subscription_ids == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000003"]
    error_message = "An excluded or disabled subscription gets the activity-log remediation."
  }
}

run "subscriptions_scope" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["AAAAAAAA-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
  }

  assert {
    condition     = streamsec_azure_connection.this.scope == "subscriptions" && streamsec_azure_connection.this.subscription_ids == toset(["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"])
    error_message = "The connection does not list the subscriptions in lower case."
  }
  assert {
    condition     = local.scope_ids == ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "Reader is not granted at each listed subscription."
  }
  assert {
    condition     = length(streamsec_azure_connection_ack.this.management_groups) == 0 && length(data.azurerm_management_group.this) == 0
    error_message = "A subscriptions connection reads no management group."
  }
  assert {
    condition = keys(module.report_back.deployments) == [
      "activity/aaaaaaaa-0000-4000-8000-000000000001",
      "activity/aaaaaaaa-0000-4000-8000-000000000002",
      "hub/aaaaaaaa-0000-4000-8000-000000000001",
      "install/aaaaaaaa-0000-4000-8000-000000000001",
      "install/aaaaaaaa-0000-4000-8000-000000000002",
    ]
    error_message = "A subscriptions connection writes install and activity records per subscription and one hub record."
  }
  assert {
    condition = alltrue([
      module.report_back.deployments["install/aaaaaaaa-0000-4000-8000-000000000002"].name == "streamsec-ab12",
      module.report_back.deployments["install/aaaaaaaa-0000-4000-8000-000000000002"].scope_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002",
      keys(local.records["install/aaaaaaaa-0000-4000-8000-000000000002"].parameters) == ["eventHubSubscription", "settings"],
      local.records["install/aaaaaaaa-0000-4000-8000-000000000002"].parameters.eventHubSubscription == "aaaaaaaa-0000-4000-8000-000000000001",
    ])
    error_message = "The install record does not name the Event Hub subscription."
  }
  assert {
    condition     = module.report_back.deployments["hub/aaaaaaaa-0000-4000-8000-000000000001"].name == "streamsec-ab12-hub" && module.report_back.deployments["hub/aaaaaaaa-0000-4000-8000-000000000001"].scope_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001" && keys(local.records["hub/aaaaaaaa-0000-4000-8000-000000000001"].parameters) == ["settings"]
    error_message = "The hub record is not streamsec-<short_id>-hub at the Event Hub subscription."
  }
  assert {
    condition     = module.report_back.deployments["activity/aaaaaaaa-0000-4000-8000-000000000002"].name == "streamsec-ab12-activity"
    error_message = "The activity record is not streamsec-<short_id>-activity."
  }
  assert {
    condition     = alltrue([for key, record in module.report_back.deployments : record.scope_id == "/subscriptions/${split("/", key)[1]}" && record.parameters.templateVersion == "2.0.0"])
    error_message = "A subscription's install record is not in that subscription, or does not carry the template version."
  }
  assert {
    condition     = length(azurerm_role_definition.list_keys) == 0
    error_message = "A subscriptions connection sets activity logs directly, without a policy."
  }
}

run "subscriptions_scope_own_hub" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    realtime         = "own"
    own_hub = {
      namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name         = "corp-events"
    }
  }

  assert {
    condition     = keys(module.report_back.deployments) == ["hub/aaaaaaaa-0000-4000-8000-000000000001", "install/aaaaaaaa-0000-4000-8000-000000000001", "install/aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "With an own Event Hub a subscription gets an activity record, or loses its install record or the hub record."
  }
  assert {
    condition     = module.report_back.deployments["hub/aaaaaaaa-0000-4000-8000-000000000001"].parameters.ownHubNamespaceId == "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp" && module.report_back.deployments["hub/aaaaaaaa-0000-4000-8000-000000000001"].parameters.ownHubName == "corp-events"
    error_message = "The hub record does not name the own Event Hub."
  }
}

run "subscriptions_scope_entra_only" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    realtime         = "off"
    entra_logs       = {}
  }

  assert {
    condition = keys(module.report_back.deployments) == [
      "hub/aaaaaaaa-0000-4000-8000-000000000001",
      "install/aaaaaaaa-0000-4000-8000-000000000001",
      "install/aaaaaaaa-0000-4000-8000-000000000002",
    ]
    error_message = "Without realtime events there is no activity record, but Entra ID logs still need the hub record."
  }
  assert {
    condition     = local.records["install/aaaaaaaa-0000-4000-8000-000000000002"].parameters.eventHubSubscription == "aaaaaaaa-0000-4000-8000-000000000001"
    error_message = "The install record does not name the Event Hub subscription."
  }
}

run "subscriptions_scope_without_hub" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000002"]
    realtime         = "off"
  }

  assert {
    condition     = keys(module.report_back.deployments) == ["install/aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "Without an Event Hub only the install records are written."
  }
  assert {
    condition     = local.records["install/aaaaaaaa-0000-4000-8000-000000000002"].parameters.eventHubSubscription == ""
    error_message = "Without an Event Hub the install record names no Event Hub subscription."
  }
  assert {
    condition     = length(azurerm_resource_group.this) == 0
    error_message = "Without an Event Hub no resource group is created."
  }
}

run "subscriptions_scope_keeps_disabled_subscription" {
  command = plan

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000004"]
  }

  assert {
    condition = keys(module.report_back.deployments) == [
      "activity/aaaaaaaa-0000-4000-8000-000000000001",
      "hub/aaaaaaaa-0000-4000-8000-000000000001",
      "install/aaaaaaaa-0000-4000-8000-000000000001",
    ]
    error_message = "A new connection writes install records in a disabled subscription, which Azure refuses."
  }
  assert {
    condition     = streamsec_azure_connection.this.subscription_ids == toset(["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000004"])
    error_message = "A listed subscription is left out of the connection."
  }
}
