mock_provider "azurerm" {
  source = "./tests/mocks/azurerm"
}
mock_provider "azuread" {
  source = "./tests/mocks/azuread"
}
mock_provider "azapi" {}
mock_provider "streamsec" {
  source = "./tests/mocks/streamsec"
}
mock_provider "time" {}

variables {
  display_name = "Contoso"
  location     = "eastus"
}

override_data {
  target = data.azapi_resource_list.remediations["aaaaaaaa-0000-4000-8000-000000000002"]
  values = {
    output = { names = ["remediate-kv-diag-main-zz99-2beb12f4", "remediate-kv-diag-main-ab12-2beb12f4", "streamsec-zz99-activity", "streamsec-ab12-activity"] }
  }
}

override_data {
  target = data.azapi_resource_list.records["aaaaaaaa-0000-4000-8000-000000000002"]
  values = {
    output = {
      records = [
        {
          name     = "streamsec-ab12"
          location = "eastus"
          parameters = {
            connectionToken      = { type = "String", value = "Kq7Zp2Xw" }
            templateVersion      = { type = "String", value = "2.0.0" }
            eventHubSubscription = { type = "String", value = "aaaaaaaa-0000-4000-8000-000000000001" }
            settings             = { type = "String", value = "{\"entra\":null,\"own_hub\":null,\"realtime\":\"stream\"}" }
          }
        },
        {
          name     = "streamsec-ab12-activity"
          location = "eastus"
          parameters = {
            connectionToken = { type = "String", value = "Kq7Zp2Xw" }
            templateVersion = { type = "String", value = "2.0.0" }
            settings        = { type = "String", value = "{\"entra\":null,\"own_hub\":null,\"realtime\":\"stream\"}" }
          }
        },
      ]
    }
  }
}

run "tenant_install" {
  state_key = "tenant"

  variables {
    key_vault_logs = true
  }

  assert {
    condition     = keys(azapi_resource_action.remediation) == ["key_vault/main/aaaaaaaa-0000-4000-8000-000000000001", "key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "The enabled subscriptions are not remediated on install."
  }
  assert {
    condition     = module.activity_logs[0].remediated_subscription_ids == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "The enabled subscriptions do not get the activity-log remediation on install."
  }
}

run "wait_for_a_later_second" {
  module {
    source = "./tests/wait"
  }
}

run "tenant_after_subscription_disabled" {
  command   = plan
  state_key = "tenant"

  variables {
    key_vault_logs = true
  }

  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
      ]
    }
  }

  assert {
    condition     = keys(module.key_vault_logs) == ["7e7e0000-0000-4000-8000-000000000001/main"] && keys(module.report_back.deployments) == ["install/7e7e0000-0000-4000-8000-000000000001", "policy/7e7e0000-0000-4000-8000-000000000001"]
    error_message = "Disabling a subscription changes the policies or the install records at the group."
  }
  assert {
    condition     = keys(data.azapi_resource_list.remediations) == ["aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "The disabled subscription's remediations are not read, so its remediation cannot be kept."
  }
  assert {
    condition     = keys(azapi_resource_action.remediation) == ["key_vault/main/aaaaaaaa-0000-4000-8000-000000000001", "key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "Disabling a subscription plans its remediation for destroy."
  }
  assert {
    condition     = azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.PolicyInsights/remediations/remediate-kv-diag-main-ab12-2beb12f4"
    error_message = "Disabling a subscription changes its remediation, which then runs again there and Azure refuses."
  }
  assert {
    condition     = module.activity_logs[0].remediated_subscription_ids == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "Disabling a subscription plans its activity-log remediation for destroy."
  }
}

run "tenant_disabled_subscription_excluded" {
  command   = plan
  state_key = "tenant"

  variables {
    key_vault_logs            = true
    excluded_subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000002"]
  }

  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
      ]
    }
  }

  assert {
    condition     = length(data.azapi_resource_list.remediations) == 0
    error_message = "An excluded disabled subscription is still read, so a read that fails there blocks every plan."
  }
}

run "tenant_nothing_to_remediate" {
  command   = plan
  state_key = "tenant"

  variables {
    realtime = "off"
  }

  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
      ]
    }
  }

  assert {
    condition     = length(data.azapi_resource_list.remediations) == 0
    error_message = "A disabled subscription is read although no policy remediates."
  }
}

run "tenant_new_event_hub_while_subscription_disabled" {
  command   = plan
  state_key = "tenant"

  variables {
    realtime = "own"
    own_hub = {
      namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name         = "corp-events"
    }
    key_vault_logs = true
  }

  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
      ]
    }
  }

  assert {
    condition     = keys(azapi_resource_action.remediation) == ["key_vault/main/aaaaaaaa-0000-4000-8000-000000000001", "key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "A new Event Hub changes which subscriptions are remediated."
  }
  assert {
    condition     = azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000001"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.PolicyInsights/remediations/remediate-kv-diag-main-ab12-7f6317ac"
    error_message = "An enabled subscription is not remediated again toward the new Event Hub."
  }
  assert {
    condition     = azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.PolicyInsights/remediations/remediate-kv-diag-main-ab12-2beb12f4"
    error_message = "A remediation to the new Event Hub is planned in a disabled subscription, which Azure refuses."
  }
}

run "tenant_new_log_policy_while_subscription_disabled" {
  command   = plan
  state_key = "tenant"

  variables {
    key_vault_logs    = true
    storage_blob_logs = true
  }

  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
      ]
    }
  }

  assert {
    condition = keys(azapi_resource_action.remediation) == [
      "key_vault/main/aaaaaaaa-0000-4000-8000-000000000001",
      "key_vault/main/aaaaaaaa-0000-4000-8000-000000000002",
      "storage_blob/main/aaaaaaaa-0000-4000-8000-000000000001",
    ]
    error_message = "A new policy's remediation is planned in a disabled subscription, or its existing one is dropped."
  }
}

run "tenant_new_subscription_found_disabled" {
  state_key = "tenant"

  variables {
    key_vault_logs = true
  }

  override_data {
    target = data.azurerm_management_group.this["7e7e0000-0000-4000-8000-000000000001"]
    values = {
      all_subscription_ids = ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000004"]
    }
  }
  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000004", state = "Disabled" },
      ]
    }
  }
  override_data {
    target = data.azapi_resource_list.remediations["aaaaaaaa-0000-4000-8000-000000000004"]
    values = {
      output = { names = ["remediate-kv-diag-main-zz99-2beb12f4", "remediate-kv-diag-main-2beb12f4", "streamsec-zz99-activity"] }
    }
  }

  assert {
    condition     = !contains(keys(azapi_resource_action.remediation), "key_vault/main/aaaaaaaa-0000-4000-8000-000000000004")
    error_message = "A subscription found disabled is remediated, as another connection's tasks there count as this one's."
  }
  assert {
    condition     = !contains(module.activity_logs[0].remediated_subscription_ids, "aaaaaaaa-0000-4000-8000-000000000004")
    error_message = "A subscription found disabled gets the activity-log remediation, as another connection's task there counts as this one's."
  }
}

run "tenant_subscription_enabled_later" {
  state_key = "tenant"

  variables {
    key_vault_logs = true
  }

  override_data {
    target = data.azurerm_management_group.this["7e7e0000-0000-4000-8000-000000000001"]
    values = {
      all_subscription_ids = ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000004"]
    }
  }
  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000004", state = "Enabled" },
      ]
    }
  }

  assert {
    condition     = contains(keys(azapi_resource_action.remediation), "key_vault/main/aaaaaaaa-0000-4000-8000-000000000004")
    error_message = "A subscription found disabled is not remediated once it is enabled."
  }
  assert {
    condition     = contains(module.activity_logs[0].remediated_subscription_ids, "aaaaaaaa-0000-4000-8000-000000000004")
    error_message = "A subscription found disabled does not get the activity-log remediation once it is enabled."
  }
}

run "tenant_subscription_disabled_again" {
  command   = plan
  state_key = "tenant"

  variables {
    key_vault_logs = true
  }

  override_data {
    target = data.azurerm_management_group.this["7e7e0000-0000-4000-8000-000000000001"]
    values = {
      all_subscription_ids = ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000001", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000004"]
    }
  }
  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000004", state = "Disabled" },
      ]
    }
  }
  override_data {
    target = data.azapi_resource_list.remediations["aaaaaaaa-0000-4000-8000-000000000004"]
    values = {
      output = { names = ["remediate-kv-diag-main-ab12-2beb12f4", "remediate-kv-diag-main-zz99-2beb12f4", "streamsec-ab12-activity"] }
    }
  }

  assert {
    condition     = azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000004"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000004/providers/Microsoft.PolicyInsights/remediations/remediate-kv-diag-main-ab12-2beb12f4"
    error_message = "A subscription enabled after it was found disabled loses or changes its remediation when it is disabled again, so enabling it reruns the task."
  }
  assert {
    condition     = contains(module.activity_logs[0].remediated_subscription_ids, "aaaaaaaa-0000-4000-8000-000000000004")
    error_message = "A subscription enabled after it was found disabled loses its activity-log remediation when it is disabled again."
  }
}

run "tenant_new_event_hub_applied_while_subscription_disabled" {
  state_key = "tenant"

  variables {
    realtime = "own"
    own_hub = {
      namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name         = "corp-events"
    }
    key_vault_logs = true
  }

  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
      ]
    }
  }

  assert {
    condition     = azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.PolicyInsights/remediations/remediate-kv-diag-main-ab12-2beb12f4"
    error_message = "A remediation to the new Event Hub runs in a disabled subscription, which Azure refuses."
  }
}

run "tenant_enabled_after_new_event_hub" {
  command   = plan
  state_key = "tenant"

  variables {
    realtime = "own"
    own_hub = {
      namespace_id = "/subscriptions/bbbbbbbb-0000-4000-8000-000000000001/resourceGroups/rg-hub/providers/Microsoft.EventHub/namespaces/evhns-corp"
      name         = "corp-events"
    }
    key_vault_logs = true
  }

  assert {
    condition     = azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].resource_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.PolicyInsights/remediations/remediate-kv-diag-main-ab12-7f6317ac"
    error_message = "A subscription enabled again is not remediated toward the Event Hub set while it was disabled."
  }
}

run "management_groups_install" {
  state_key = "groups"

  variables {
    scope                = "management_groups"
    management_group_ids = ["mg-platform", "mg-workloads"]
    key_vault_logs       = true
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
      all_subscription_ids = ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000003"]
    }
  }
  override_resource {
    target = module.key_vault_logs["mg-platform/main"].azurerm_management_group_policy_assignment.kv_diag[0]
    values = { id = "/providers/Microsoft.Management/managementGroups/mg-platform/providers/Microsoft.Authorization/policyAssignments/ss-kv-diag-main", identity = { principal_id = "3a3a0000-0000-4000-8000-000000000001", tenant_id = "7e7e0000-0000-4000-8000-000000000001" } }
  }
  override_resource {
    target = module.key_vault_logs["mg-workloads/main"].azurerm_management_group_policy_assignment.kv_diag[0]
    values = { id = "/providers/Microsoft.Management/managementGroups/mg-workloads/providers/Microsoft.Authorization/policyAssignments/ss-kv-diag-main", identity = { principal_id = "3a3a0000-0000-4000-8000-000000000001", tenant_id = "7e7e0000-0000-4000-8000-000000000001" } }
  }
}

run "management_groups_reordered" {
  command   = plan
  state_key = "groups"

  variables {
    scope                = "management_groups"
    management_group_ids = ["mg-workloads", "mg-platform"]
    key_vault_logs       = true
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
      all_subscription_ids = ["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000003"]
    }
  }

  assert {
    condition = keys(azapi_resource_action.remediation) == [
      "key_vault/main/aaaaaaaa-0000-4000-8000-000000000001",
      "key_vault/main/aaaaaaaa-0000-4000-8000-000000000002",
      "key_vault/main/aaaaaaaa-0000-4000-8000-000000000003",
    ]
    error_message = "Reordering the groups replaces remediations, which then run again."
  }
  assert {
    condition = alltrue([
      module.key_vault_logs["mg-workloads/main"].remediations["aaaaaaaa-0000-4000-8000-000000000002"].policy_assignment_id != module.key_vault_logs["mg-platform/main"].remediations["aaaaaaaa-0000-4000-8000-000000000001"].policy_assignment_id,
      azapi_resource_action.remediation["key_vault/main/aaaaaaaa-0000-4000-8000-000000000002"].body.properties.policyAssignmentId == module.key_vault_logs["mg-platform/main"].remediations["aaaaaaaa-0000-4000-8000-000000000001"].policy_assignment_id,
    ])
    error_message = "Reordering the groups changes the remediation of a subscription under both, so it runs again there, also when the subscription is disabled."
  }
}

run "activity_logs_module_install" {
  state_key = "activity"

  module {
    source = "./modules/activity-logs"
  }

  variables {
    short_id                       = "ab12"
    location                       = "eastus"
    eventhub_name                  = "lightlytics-cloud-events"
    eventhub_authorization_rule_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send"
    list_keys_role_definition_id   = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"
    management_groups = {
      "mg-platform"  = ["aaaaaaaa-0000-4000-8000-000000000001"]
      "mg-workloads" = ["aaaaaaaa-0000-4000-8000-000000000003"]
    }
  }

  override_resource {
    target = azurerm_management_group_policy_assignment.this["mg-platform"]
    values = { id = "/providers/Microsoft.Management/managementGroups/mg-platform/providers/Microsoft.Authorization/policyAssignments/streamsec-ab12", identity = { principal_id = "3a3a0000-0000-4000-8000-000000000001", tenant_id = "7e7e0000-0000-4000-8000-000000000001" } }
  }
  override_resource {
    target = azurerm_management_group_policy_assignment.this["mg-workloads"]
    values = { id = "/providers/Microsoft.Management/managementGroups/mg-workloads/providers/Microsoft.Authorization/policyAssignments/streamsec-ab12", identity = { principal_id = "3a3a0000-0000-4000-8000-000000000001", tenant_id = "7e7e0000-0000-4000-8000-000000000001" } }
  }
}

run "activity_logs_module_subscription_moves_group" {
  command   = plan
  state_key = "activity"

  module {
    source = "./modules/activity-logs"
  }

  variables {
    short_id                       = "ab12"
    location                       = "eastus"
    eventhub_name                  = "lightlytics-cloud-events"
    eventhub_authorization_rule_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send"
    list_keys_role_definition_id   = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"
    management_groups = {
      "mg-platform"  = []
      "mg-workloads" = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000003"]
    }
  }

  assert {
    condition = alltrue([
      keys(azapi_resource_action.remediation) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000003"],
      azurerm_management_group_policy_assignment.this["mg-platform"].id != azurerm_management_group_policy_assignment.this["mg-workloads"].id,
      azapi_resource_action.remediation["aaaaaaaa-0000-4000-8000-000000000001"].body.properties.policyAssignmentId == azurerm_management_group_policy_assignment.this["mg-platform"].id,
    ])
    error_message = "A subscription that moves to another group is remediated again, also when it is disabled."
  }
}

run "subscriptions_install" {
  state_key = "subscriptions"

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
  }

  assert {
    condition     = contains(keys(module.report_back.deployments), "activity/aaaaaaaa-0000-4000-8000-000000000002")
    error_message = "The second subscription is not set up on install."
  }
}

run "wait_after_subscriptions_install" {
  state_key = "wait_after_subscriptions_install"

  module {
    source = "./tests/wait"
  }
}

run "subscriptions_after_subscription_disabled" {
  command   = plan
  state_key = "subscriptions"

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
  }

  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
      ]
    }
  }

  assert {
    condition = keys(module.report_back.deployments) == [
      "activity/aaaaaaaa-0000-4000-8000-000000000001",
      "activity/aaaaaaaa-0000-4000-8000-000000000002",
      "hub/aaaaaaaa-0000-4000-8000-000000000001",
      "install/aaaaaaaa-0000-4000-8000-000000000001",
      "install/aaaaaaaa-0000-4000-8000-000000000002",
    ]
    error_message = "Disabling a listed subscription plans a destroy in it."
  }
  assert {
    condition     = streamsec_azure_connection.this.subscription_ids == toset(["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"])
    error_message = "Disabling a listed subscription takes it out of the connection."
  }
}

run "subscriptions_entra_change_while_subscription_disabled" {
  command   = plan
  state_key = "subscriptions"

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    entra_logs       = {}
  }

  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
      ]
    }
  }

  assert {
    condition     = keys(data.azapi_resource_list.records) == ["aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "The install records of the disabled subscription are not read."
  }
  assert {
    condition = module.report_back.deployments["install/aaaaaaaa-0000-4000-8000-000000000002"].parameters == {
      eventHubSubscription = "aaaaaaaa-0000-4000-8000-000000000001"
      settings             = "{\"entra\":null,\"own_hub\":null,\"realtime\":\"stream\"}"
      templateVersion      = "2.0.0"
      } && module.report_back.deployments["activity/aaaaaaaa-0000-4000-8000-000000000002"].parameters == {
      settings        = "{\"entra\":null,\"own_hub\":null,\"realtime\":\"stream\"}"
      templateVersion = "2.0.0"
    }
    error_message = "An Entra change rewrites the install records of a disabled subscription, which Azure refuses, blocking the change and the acknowledgement."
  }
  assert {
    condition     = jsondecode(module.report_back.deployments["install/aaaaaaaa-0000-4000-8000-000000000001"].parameters.settings).entra == { categories = ["AuditLogs", "SignInLogs"], from_own_hub = false }
    error_message = "An Entra change does not redeploy the install records of the enabled subscriptions."
  }
}

run "subscriptions_location_change_while_subscription_disabled" {
  command   = plan
  state_key = "subscriptions"

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    location         = "westus"
  }

  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
      ]
    }
  }

  assert {
    condition     = module.report_back.deployments["install/aaaaaaaa-0000-4000-8000-000000000002"].location == "eastus" && module.report_back.deployments["activity/aaaaaaaa-0000-4000-8000-000000000002"].location == "eastus"
    error_message = "A location change moves the install records of a disabled subscription, which replaces them and Azure refuses."
  }
  assert {
    condition     = module.report_back.deployments["install/aaaaaaaa-0000-4000-8000-000000000001"].location == "westus"
    error_message = "A location change does not reach the install records of the enabled subscriptions."
  }
}

run "subscriptions_realtime_change_while_subscription_disabled" {
  command   = plan
  state_key = "subscriptions"

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    realtime         = "off"
  }

  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
      ]
    }
  }

  expect_failures = [streamsec_azure_connection_ack.this]
}

run "subscriptions_enabled_again_after_entra_change" {
  command   = plan
  state_key = "subscriptions"

  variables {
    scope            = "subscriptions"
    subscription_ids = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    entra_logs       = {}
  }

  assert {
    condition     = length(data.azapi_resource_list.records) == 0
    error_message = "The install records are read with no disabled subscription."
  }
  assert {
    condition     = jsondecode(module.report_back.deployments["install/aaaaaaaa-0000-4000-8000-000000000002"].parameters.settings).entra != null && jsondecode(module.report_back.deployments["activity/aaaaaaaa-0000-4000-8000-000000000002"].parameters.settings).entra != null
    error_message = "A subscription enabled again does not get the change it was held back from."
  }
}

run "fresh_install_beside_other_connections_tasks" {
  state_key = "fresh"

  variables {
    key_vault_logs = true
  }

  override_data {
    target = data.azurerm_subscriptions.all
    values = {
      subscriptions = [
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000001", state = "Enabled" },
        { subscription_id = "aaaaaaaa-0000-4000-8000-000000000002", state = "Disabled" },
      ]
    }
  }
  override_data {
    target = data.azapi_resource_list.remediations["aaaaaaaa-0000-4000-8000-000000000002"]
    values = {
      output = { names = ["remediate-kv-diag-main-zz99-2beb12f4", "remediate-kv-diag-main-2beb12f4", "streamsec-zz99-activity"] }
    }
  }

  assert {
    condition     = length(data.azapi_resource_list.remediations) == 0
    error_message = "A new connection reads the remediations of disabled subscriptions, where it has none."
  }
  assert {
    condition     = keys(azapi_resource_action.remediation) == ["key_vault/main/aaaaaaaa-0000-4000-8000-000000000001"]
    error_message = "A new connection remediates a disabled subscription that holds another connection's tasks, which Azure refuses."
  }
  assert {
    condition     = module.activity_logs[0].remediated_subscription_ids == ["aaaaaaaa-0000-4000-8000-000000000001"]
    error_message = "A new connection runs the activity-log remediation in a disabled subscription that holds another connection's task."
  }
}
