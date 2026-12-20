mock_provider "azurerm" {
  source          = "./tests/mocks/azurerm"
  override_during = plan
}

variables {
  subscriptions                            = ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
  location                                 = "eastus"
  region_key                               = "main"
  eventhub_namespace_authorization_rule_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send"
  eventhub_name                            = "lightlytics-cloud-events"
  policy_identity_id                       = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.ManagedIdentity/userAssignedIdentities/id-streamsec-policy"
}

run "key_vault_default_per_subscription" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-kv"
  }

  assert {
    condition     = azurerm_policy_definition.kv_diag_eventhub.name == "ss-kv-diag-eh-main" && azurerm_policy_definition.kv_diag_eventhub.management_group_id == null
    error_message = "Without management_group_id the definition is not in the current subscription."
  }
  assert {
    condition     = keys(azurerm_subscription_policy_assignment.kv_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"] && length(azurerm_management_group_policy_assignment.kv_diag) == 0
    error_message = "Without management_group_id the policy is not assigned in each subscription."
  }
  assert {
    condition     = azurerm_subscription_policy_assignment.kv_diag["aaaaaaaa-0000-4000-8000-000000000002"].name == "ss-kv-diag-main" && azurerm_subscription_policy_assignment.kv_diag["aaaaaaaa-0000-4000-8000-000000000002"].subscription_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"
    error_message = "The per-subscription assignment changed."
  }
  assert {
    condition     = jsondecode(azurerm_subscription_policy_assignment.kv_diag["aaaaaaaa-0000-4000-8000-000000000001"].parameters).profileName.value == "streamsec-diag-kv-main" && jsondecode(azurerm_subscription_policy_assignment.kv_diag["aaaaaaaa-0000-4000-8000-000000000001"].parameters).eventHubName.value == "lightlytics-cloud-events"
    error_message = "The assignment parameters changed."
  }
  assert {
    condition     = keys(azurerm_subscription_policy_remediation.kv_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"] && azurerm_subscription_policy_remediation.kv_diag["aaaaaaaa-0000-4000-8000-000000000001"].name == "remediate-kv-diag-main"
    error_message = "Each subscription is not remediated."
  }
  assert {
    condition     = azurerm_subscription_policy_remediation.kv_diag["aaaaaaaa-0000-4000-8000-000000000002"].policy_assignment_id == azurerm_subscription_policy_assignment.kv_diag["aaaaaaaa-0000-4000-8000-000000000002"].id
    error_message = "The remediation does not use the subscription's assignment."
  }
  assert {
    condition     = azurerm_subscription_policy_assignment.kv_diag["aaaaaaaa-0000-4000-8000-000000000001"].identity[0].type == "UserAssigned" && length(azurerm_role_assignment.policy) + length(azurerm_role_assignment.list_keys) == 0
    error_message = "The given policy identity is not used, or roles are granted beside it."
  }
  assert {
    condition     = output.remediations == null && keys(azurerm_subscription_policy_remediation.kv_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "By default the module does not remediate each subscription itself, as 1.x did."
  }
  assert {
    condition     = azurerm_policy_definition.kv_diag_eventhub.policy_rule == jsonencode(jsondecode(file("./modules/diagnostic-policy-kv/kv_policy.json")).policyRule)
    error_message = "By default the policy rule is not the 1.x one."
  }
}

run "key_vault_at_management_group" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-kv"
  }

  variables {
    management_group_id = "/providers/Microsoft.Management/managementGroups/mg-platform"
  }

  override_resource {
    target          = azurerm_management_group_policy_assignment.kv_diag[0]
    override_during = plan
    values = {
      id = "/providers/Microsoft.Management/managementGroups/mg-platform/providers/Microsoft.Authorization/policyAssignments/ss-kv-diag-main"
    }
  }

  assert {
    condition     = azurerm_policy_definition.kv_diag_eventhub.management_group_id == "/providers/Microsoft.Management/managementGroups/mg-platform"
    error_message = "The definition is not at the management group."
  }
  assert {
    condition     = length(azurerm_subscription_policy_assignment.kv_diag) == 0
    error_message = "The policy is still assigned per subscription."
  }
  assert {
    condition = alltrue([
      azurerm_management_group_policy_assignment.kv_diag[0].name == "ss-kv-diag-main",
      azurerm_management_group_policy_assignment.kv_diag[0].management_group_id == "/providers/Microsoft.Management/managementGroups/mg-platform",
      azurerm_management_group_policy_assignment.kv_diag[0].location == "eastus",
      azurerm_management_group_policy_assignment.kv_diag[0].identity[0].type == "UserAssigned",
      jsondecode(azurerm_management_group_policy_assignment.kv_diag[0].parameters).profileName.value == "streamsec-diag-kv-main",
    ])
    error_message = "The group assignment is not the per-subscription assignment moved to the group."
  }
  assert {
    condition     = length(azurerm_role_assignment.policy) + length(azurerm_role_assignment.list_keys) == 0
    error_message = "Roles are granted beside the given policy identity."
  }
  assert {
    condition = alltrue([
      for remediation in values(azurerm_subscription_policy_remediation.kv_diag) :
      remediation.policy_assignment_id == "/providers/Microsoft.Management/managementGroups/mg-platform/providers/Microsoft.Authorization/policyAssignments/ss-kv-diag-main"
    ]) && keys(azurerm_subscription_policy_remediation.kv_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "Each subscription is not remediated against the group assignment."
  }
}

run "storage_blob_default_per_subscription" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-sa"
  }

  assert {
    condition     = azurerm_policy_definition.sa_blob_diag_eventhub.name == "ss-sa-blob-diag-eh-main" && azurerm_policy_definition.sa_blob_diag_eventhub.management_group_id == null
    error_message = "Without management_group_id the definition is not in the current subscription."
  }
  assert {
    condition     = keys(azurerm_subscription_policy_assignment.sa_blob_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"] && length(azurerm_management_group_policy_assignment.sa_blob_diag) == 0
    error_message = "Without management_group_id the policy is not assigned in each subscription."
  }
  assert {
    condition     = azurerm_subscription_policy_assignment.sa_blob_diag["aaaaaaaa-0000-4000-8000-000000000002"].name == "ss-sa-diag-main" && azurerm_subscription_policy_assignment.sa_blob_diag["aaaaaaaa-0000-4000-8000-000000000002"].subscription_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"
    error_message = "The per-subscription assignment changed."
  }
  assert {
    condition     = jsondecode(azurerm_subscription_policy_assignment.sa_blob_diag["aaaaaaaa-0000-4000-8000-000000000001"].parameters).profileName.value == "streamsec-diag-sa-main" && jsondecode(azurerm_subscription_policy_assignment.sa_blob_diag["aaaaaaaa-0000-4000-8000-000000000001"].parameters).eventHubName.value == "lightlytics-cloud-events"
    error_message = "The assignment parameters changed."
  }
  assert {
    condition     = keys(azurerm_subscription_policy_remediation.sa_blob_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"] && azurerm_subscription_policy_remediation.sa_blob_diag["aaaaaaaa-0000-4000-8000-000000000001"].name == "remediate-sa-diag-main"
    error_message = "Each subscription is not remediated."
  }
  assert {
    condition     = azurerm_subscription_policy_remediation.sa_blob_diag["aaaaaaaa-0000-4000-8000-000000000002"].policy_assignment_id == azurerm_subscription_policy_assignment.sa_blob_diag["aaaaaaaa-0000-4000-8000-000000000002"].id
    error_message = "The remediation does not use the subscription's assignment."
  }
  assert {
    condition     = azurerm_subscription_policy_assignment.sa_blob_diag["aaaaaaaa-0000-4000-8000-000000000001"].identity[0].type == "UserAssigned" && length(azurerm_role_assignment.policy) + length(azurerm_role_assignment.list_keys) == 0
    error_message = "The given policy identity is not used, or roles are granted beside it."
  }
  assert {
    condition     = output.remediations == null && keys(azurerm_subscription_policy_remediation.sa_blob_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "By default the module does not remediate each subscription itself, as 1.x did."
  }
  assert {
    condition     = azurerm_policy_definition.sa_blob_diag_eventhub.policy_rule == jsonencode(jsondecode(file("./modules/diagnostic-policy-sa/sa_blob_policy.json")).policyRule)
    error_message = "By default the policy rule is not the 1.x one."
  }
}

run "storage_blob_at_management_group" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-sa"
  }

  variables {
    management_group_id = "/providers/Microsoft.Management/managementGroups/mg-platform"
  }

  override_resource {
    target          = azurerm_management_group_policy_assignment.sa_blob_diag[0]
    override_during = plan
    values = {
      id = "/providers/Microsoft.Management/managementGroups/mg-platform/providers/Microsoft.Authorization/policyAssignments/ss-sa-diag-main"
    }
  }

  assert {
    condition     = azurerm_policy_definition.sa_blob_diag_eventhub.management_group_id == "/providers/Microsoft.Management/managementGroups/mg-platform"
    error_message = "The definition is not at the management group."
  }
  assert {
    condition     = length(azurerm_subscription_policy_assignment.sa_blob_diag) == 0
    error_message = "The policy is still assigned per subscription."
  }
  assert {
    condition = alltrue([
      azurerm_management_group_policy_assignment.sa_blob_diag[0].name == "ss-sa-diag-main",
      azurerm_management_group_policy_assignment.sa_blob_diag[0].management_group_id == "/providers/Microsoft.Management/managementGroups/mg-platform",
      azurerm_management_group_policy_assignment.sa_blob_diag[0].location == "eastus",
      azurerm_management_group_policy_assignment.sa_blob_diag[0].identity[0].type == "UserAssigned",
      jsondecode(azurerm_management_group_policy_assignment.sa_blob_diag[0].parameters).profileName.value == "streamsec-diag-sa-main",
    ])
    error_message = "The group assignment is not the per-subscription assignment moved to the group."
  }
  assert {
    condition     = length(azurerm_role_assignment.policy) + length(azurerm_role_assignment.list_keys) == 0
    error_message = "Roles are granted beside the given policy identity."
  }
  assert {
    condition = alltrue([
      for remediation in values(azurerm_subscription_policy_remediation.sa_blob_diag) :
      remediation.policy_assignment_id == "/providers/Microsoft.Management/managementGroups/mg-platform/providers/Microsoft.Authorization/policyAssignments/ss-sa-diag-main"
    ]) && keys(azurerm_subscription_policy_remediation.sa_blob_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "Each subscription is not remediated against the group assignment."
  }
}

run "storage_file_default_per_subscription" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-sa-files"
  }

  assert {
    condition     = azurerm_policy_definition.sa_file_diag_eventhub.name == "ss-sa-file-diag-eh-main" && azurerm_policy_definition.sa_file_diag_eventhub.management_group_id == null
    error_message = "Without management_group_id the definition is not in the current subscription."
  }
  assert {
    condition     = keys(azurerm_subscription_policy_assignment.sa_file_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"] && length(azurerm_management_group_policy_assignment.sa_file_diag) == 0
    error_message = "Without management_group_id the policy is not assigned in each subscription."
  }
  assert {
    condition     = azurerm_subscription_policy_assignment.sa_file_diag["aaaaaaaa-0000-4000-8000-000000000002"].name == "ss-sa-file-main" && azurerm_subscription_policy_assignment.sa_file_diag["aaaaaaaa-0000-4000-8000-000000000002"].subscription_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"
    error_message = "The per-subscription assignment changed."
  }
  assert {
    condition     = jsondecode(azurerm_subscription_policy_assignment.sa_file_diag["aaaaaaaa-0000-4000-8000-000000000001"].parameters).profileName.value == "streamsec-diag-sa-files-main" && jsondecode(azurerm_subscription_policy_assignment.sa_file_diag["aaaaaaaa-0000-4000-8000-000000000001"].parameters).eventHubName.value == "lightlytics-cloud-events"
    error_message = "The assignment parameters changed."
  }
  assert {
    condition     = keys(azurerm_subscription_policy_remediation.sa_file_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"] && azurerm_subscription_policy_remediation.sa_file_diag["aaaaaaaa-0000-4000-8000-000000000001"].name == "remediate-sa-file-main"
    error_message = "Each subscription is not remediated."
  }
  assert {
    condition     = azurerm_subscription_policy_remediation.sa_file_diag["aaaaaaaa-0000-4000-8000-000000000002"].policy_assignment_id == azurerm_subscription_policy_assignment.sa_file_diag["aaaaaaaa-0000-4000-8000-000000000002"].id
    error_message = "The remediation does not use the subscription's assignment."
  }
  assert {
    condition     = azurerm_subscription_policy_assignment.sa_file_diag["aaaaaaaa-0000-4000-8000-000000000001"].identity[0].type == "UserAssigned" && length(azurerm_role_assignment.policy) + length(azurerm_role_assignment.list_keys) == 0
    error_message = "The given policy identity is not used, or roles are granted beside it."
  }
  assert {
    condition     = output.remediations == null && keys(azurerm_subscription_policy_remediation.sa_file_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "By default the module does not remediate each subscription itself, as 1.x did."
  }
  assert {
    condition     = azurerm_policy_definition.sa_file_diag_eventhub.policy_rule == jsonencode(jsondecode(file("./modules/diagnostic-policy-sa-files/sa_file_policy.json")).policyRule)
    error_message = "By default the policy rule is not the 1.x one."
  }
}

run "storage_file_at_management_group" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-sa-files"
  }

  variables {
    management_group_id = "/providers/Microsoft.Management/managementGroups/mg-platform"
  }

  override_resource {
    target          = azurerm_management_group_policy_assignment.sa_file_diag[0]
    override_during = plan
    values = {
      id = "/providers/Microsoft.Management/managementGroups/mg-platform/providers/Microsoft.Authorization/policyAssignments/ss-sa-file-main"
    }
  }

  assert {
    condition     = azurerm_policy_definition.sa_file_diag_eventhub.management_group_id == "/providers/Microsoft.Management/managementGroups/mg-platform"
    error_message = "The definition is not at the management group."
  }
  assert {
    condition     = length(azurerm_subscription_policy_assignment.sa_file_diag) == 0
    error_message = "The policy is still assigned per subscription."
  }
  assert {
    condition = alltrue([
      azurerm_management_group_policy_assignment.sa_file_diag[0].name == "ss-sa-file-main",
      azurerm_management_group_policy_assignment.sa_file_diag[0].management_group_id == "/providers/Microsoft.Management/managementGroups/mg-platform",
      azurerm_management_group_policy_assignment.sa_file_diag[0].location == "eastus",
      azurerm_management_group_policy_assignment.sa_file_diag[0].identity[0].type == "UserAssigned",
      jsondecode(azurerm_management_group_policy_assignment.sa_file_diag[0].parameters).profileName.value == "streamsec-diag-sa-files-main",
    ])
    error_message = "The group assignment is not the per-subscription assignment moved to the group."
  }
  assert {
    condition     = length(azurerm_role_assignment.policy) + length(azurerm_role_assignment.list_keys) == 0
    error_message = "Roles are granted beside the given policy identity."
  }
  assert {
    condition = alltrue([
      for remediation in values(azurerm_subscription_policy_remediation.sa_file_diag) :
      remediation.policy_assignment_id == "/providers/Microsoft.Management/managementGroups/mg-platform/providers/Microsoft.Authorization/policyAssignments/ss-sa-file-main"
    ]) && keys(azurerm_subscription_policy_remediation.sa_file_diag) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "Each subscription is not remediated against the group assignment."
  }
}

run "key_vault_system_identity_at_management_group" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-kv"
  }

  variables {
    policy_identity_id           = null
    system_identity              = true
    management_group_id          = "/providers/Microsoft.Management/managementGroups/mg-platform"
    excluded_subscription_ids    = ["aaaaaaaa-0000-4000-8000-000000000002"]
    list_keys_role_definition_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"
    policy_role_definition_ids   = { "/providers/Microsoft.Management/managementGroups/mg-platform" = "/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001" }
    create_remediations          = false
    require_destination          = true
  }

  assert {
    condition     = azurerm_management_group_policy_assignment.kv_diag[0].identity[0].type == "SystemAssigned" && azurerm_management_group_policy_assignment.kv_diag[0].identity[0].identity_ids == null
    error_message = "With system_identity the assignment has no identity of its own."
  }
  assert {
    condition     = azurerm_management_group_policy_assignment.kv_diag[0].not_scopes == tolist(["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"])
    error_message = "Excluded subscriptions are not left out of the assignment."
  }
  assert {
    condition = alltrue([
      keys(azurerm_role_assignment.policy) == ["group"],
      azurerm_role_assignment.policy["group"].scope == "/providers/Microsoft.Management/managementGroups/mg-platform",
      azurerm_role_assignment.policy["group"].role_definition_id == "/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001",
      azurerm_role_assignment.policy["group"].principal_id == azurerm_management_group_policy_assignment.kv_diag[0].identity[0].principal_id,
    ])
    error_message = "The assignment's identity does not get the given role at the group, so it cannot write diagnostic settings."
  }
  assert {
    condition = alltrue([
      for grant in concat(values(azurerm_role_assignment.policy), values(azurerm_role_assignment.list_keys)) : contains(["/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"], grant.role_definition_id)
    ])
    error_message = "The assignment's identity gets a role other than the given ones, such as Monitoring Contributor."
  }
  assert {
    condition = alltrue([
      azurerm_role_assignment.list_keys["group"].scope == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send",
      azurerm_role_assignment.list_keys["group"].role_definition_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001",
      azurerm_role_assignment.list_keys["group"].principal_id == azurerm_management_group_policy_assignment.kv_diag[0].identity[0].principal_id,
    ])
    error_message = "The assignment's identity cannot list the keys of the authorization rule."
  }
  assert {
    condition     = length(azurerm_subscription_policy_remediation.kv_diag) == 0 && keys(output.remediations) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "With create_remediations = false the module still remediates, or does not hand each subscription's remediation to the caller."
  }
  assert {
    condition     = output.remediations["aaaaaaaa-0000-4000-8000-000000000002"] == { name = "remediate-kv-diag-main", policy_assignment_id = azurerm_management_group_policy_assignment.kv_diag[0].id }
    error_message = "The handed-over remediation does not name the module's remediation and the assignment covering the subscription."
  }
  assert {
    condition = alltrue([
      contains(jsondecode(azurerm_policy_definition.kv_diag_eventhub.policy_rule).then.details.existenceCondition.allOf, { field = "Microsoft.Insights/diagnosticSettings/eventHubAuthorizationRuleId", equals = "[parameters('eventHubRuleId')]" }),
      contains(jsondecode(azurerm_policy_definition.kv_diag_eventhub.policy_rule).then.details.existenceCondition.allOf, { field = "Microsoft.Insights/diagnosticSettings/eventHubName", equals = "[parameters('eventHubName')]" }),
    ])
    error_message = "With require_destination a setting on another Event Hub still counts as compliant, so it is never re-pointed."
  }
  assert {
    condition     = jsondecode(azurerm_policy_definition.kv_diag_eventhub.policy_rule).then.details.roleDefinitionIds == ["/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001"]
    error_message = "The policy rule does not name the custom role its identity gets at the group, but Monitoring Contributor and Contributor."
  }
}

run "key_vault_system_identity_per_subscription" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-kv"
  }

  variables {
    policy_identity_id           = null
    system_identity              = true
    list_keys_role_definition_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"
    create_remediations          = false
    policy_role_definition_ids = {
      "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001" = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001"
      "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002" = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000002"
    }
  }

  assert {
    condition     = azurerm_subscription_policy_assignment.kv_diag["aaaaaaaa-0000-4000-8000-000000000002"].identity[0].type == "SystemAssigned"
    error_message = "With system_identity an assignment has no identity of its own."
  }
  assert {
    condition = alltrue([
      keys(azurerm_role_assignment.policy) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"],
      azurerm_role_assignment.policy["aaaaaaaa-0000-4000-8000-000000000002"].scope == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002",
      azurerm_role_assignment.policy["aaaaaaaa-0000-4000-8000-000000000002"].role_definition_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000002",
    ])
    error_message = "Each assignment's identity does not get its subscription's role there, so it cannot write diagnostic settings."
  }
  assert {
    condition     = keys(azurerm_role_assignment.list_keys) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"] && azurerm_role_assignment.list_keys["aaaaaaaa-0000-4000-8000-000000000001"].scope == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send"
    error_message = "Each assignment's identity cannot list the keys of the authorization rule."
  }
  assert {
    condition     = length(azurerm_subscription_policy_remediation.kv_diag) == 0 && keys(output.remediations) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "With create_remediations = false the module still remediates, or does not hand each subscription's remediation to the caller."
  }
  assert {
    condition     = output.remediations["aaaaaaaa-0000-4000-8000-000000000002"] == { name = "remediate-kv-diag-main", policy_assignment_id = azurerm_subscription_policy_assignment.kv_diag["aaaaaaaa-0000-4000-8000-000000000002"].id }
    error_message = "The handed-over remediation does not name the module's remediation and the assignment covering the subscription."
  }
  assert {
    condition     = jsondecode(azurerm_policy_definition.kv_diag_eventhub.policy_rule).then.details.roleDefinitionIds == ["/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001", "/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000002"]
    error_message = "The policy rule does not name each subscription's custom role, but Monitoring Contributor and Contributor."
  }
}

run "storage_blob_system_identity_at_management_group" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-sa"
  }

  variables {
    policy_identity_id           = null
    system_identity              = true
    management_group_id          = "/providers/Microsoft.Management/managementGroups/mg-platform"
    excluded_subscription_ids    = ["aaaaaaaa-0000-4000-8000-000000000002"]
    list_keys_role_definition_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"
    policy_role_definition_ids   = { "/providers/Microsoft.Management/managementGroups/mg-platform" = "/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001" }
    create_remediations          = false
    require_destination          = true
  }

  assert {
    condition     = azurerm_management_group_policy_assignment.sa_blob_diag[0].identity[0].type == "SystemAssigned" && azurerm_management_group_policy_assignment.sa_blob_diag[0].identity[0].identity_ids == null
    error_message = "With system_identity the assignment has no identity of its own."
  }
  assert {
    condition     = azurerm_management_group_policy_assignment.sa_blob_diag[0].not_scopes == tolist(["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"])
    error_message = "Excluded subscriptions are not left out of the assignment."
  }
  assert {
    condition = alltrue([
      keys(azurerm_role_assignment.policy) == ["group"],
      azurerm_role_assignment.policy["group"].scope == "/providers/Microsoft.Management/managementGroups/mg-platform",
      azurerm_role_assignment.policy["group"].role_definition_id == "/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001",
      azurerm_role_assignment.policy["group"].principal_id == azurerm_management_group_policy_assignment.sa_blob_diag[0].identity[0].principal_id,
    ])
    error_message = "The assignment's identity does not get the given role at the group, so it cannot write diagnostic settings."
  }
  assert {
    condition = alltrue([
      for grant in concat(values(azurerm_role_assignment.policy), values(azurerm_role_assignment.list_keys)) : contains(["/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"], grant.role_definition_id)
    ])
    error_message = "The assignment's identity gets a role other than the given ones, such as Monitoring Contributor."
  }
  assert {
    condition = alltrue([
      azurerm_role_assignment.list_keys["group"].scope == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send",
      azurerm_role_assignment.list_keys["group"].role_definition_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001",
      azurerm_role_assignment.list_keys["group"].principal_id == azurerm_management_group_policy_assignment.sa_blob_diag[0].identity[0].principal_id,
    ])
    error_message = "The assignment's identity cannot list the keys of the authorization rule."
  }
  assert {
    condition     = length(azurerm_subscription_policy_remediation.sa_blob_diag) == 0 && keys(output.remediations) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "With create_remediations = false the module still remediates, or does not hand each subscription's remediation to the caller."
  }
  assert {
    condition     = output.remediations["aaaaaaaa-0000-4000-8000-000000000002"] == { name = "remediate-sa-diag-main", policy_assignment_id = azurerm_management_group_policy_assignment.sa_blob_diag[0].id }
    error_message = "The handed-over remediation does not name the module's remediation and the assignment covering the subscription."
  }
  assert {
    condition = alltrue([
      contains(jsondecode(azurerm_policy_definition.sa_blob_diag_eventhub.policy_rule).then.details.existenceCondition.allOf, { field = "Microsoft.Insights/diagnosticSettings/eventHubAuthorizationRuleId", equals = "[parameters('eventHubRuleId')]" }),
      contains(jsondecode(azurerm_policy_definition.sa_blob_diag_eventhub.policy_rule).then.details.existenceCondition.allOf, { field = "Microsoft.Insights/diagnosticSettings/eventHubName", equals = "[parameters('eventHubName')]" }),
    ])
    error_message = "With require_destination a setting on another Event Hub still counts as compliant, so it is never re-pointed."
  }
  assert {
    condition     = jsondecode(azurerm_policy_definition.sa_blob_diag_eventhub.policy_rule).then.details.roleDefinitionIds == ["/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001"]
    error_message = "The policy rule does not name the custom role its identity gets at the group, but Monitoring Contributor and Contributor."
  }
}

run "storage_blob_system_identity_per_subscription" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-sa"
  }

  variables {
    policy_identity_id           = null
    system_identity              = true
    list_keys_role_definition_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"
    create_remediations          = false
    policy_role_definition_ids = {
      "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001" = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001"
      "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002" = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000002"
    }
  }

  assert {
    condition     = azurerm_subscription_policy_assignment.sa_blob_diag["aaaaaaaa-0000-4000-8000-000000000002"].identity[0].type == "SystemAssigned"
    error_message = "With system_identity an assignment has no identity of its own."
  }
  assert {
    condition = alltrue([
      keys(azurerm_role_assignment.policy) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"],
      azurerm_role_assignment.policy["aaaaaaaa-0000-4000-8000-000000000002"].scope == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002",
      azurerm_role_assignment.policy["aaaaaaaa-0000-4000-8000-000000000002"].role_definition_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000002",
    ])
    error_message = "Each assignment's identity does not get its subscription's role there, so it cannot write diagnostic settings."
  }
  assert {
    condition     = keys(azurerm_role_assignment.list_keys) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"] && azurerm_role_assignment.list_keys["aaaaaaaa-0000-4000-8000-000000000001"].scope == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send"
    error_message = "Each assignment's identity cannot list the keys of the authorization rule."
  }
  assert {
    condition     = length(azurerm_subscription_policy_remediation.sa_blob_diag) == 0 && keys(output.remediations) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "With create_remediations = false the module still remediates, or does not hand each subscription's remediation to the caller."
  }
  assert {
    condition     = output.remediations["aaaaaaaa-0000-4000-8000-000000000002"] == { name = "remediate-sa-diag-main", policy_assignment_id = azurerm_subscription_policy_assignment.sa_blob_diag["aaaaaaaa-0000-4000-8000-000000000002"].id }
    error_message = "The handed-over remediation does not name the module's remediation and the assignment covering the subscription."
  }
  assert {
    condition     = jsondecode(azurerm_policy_definition.sa_blob_diag_eventhub.policy_rule).then.details.roleDefinitionIds == ["/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001", "/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000002"]
    error_message = "The policy rule does not name each subscription's custom role, but Monitoring Contributor and Contributor."
  }
}

run "storage_file_system_identity_at_management_group" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-sa-files"
  }

  variables {
    policy_identity_id           = null
    system_identity              = true
    management_group_id          = "/providers/Microsoft.Management/managementGroups/mg-platform"
    excluded_subscription_ids    = ["aaaaaaaa-0000-4000-8000-000000000002"]
    list_keys_role_definition_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"
    policy_role_definition_ids   = { "/providers/Microsoft.Management/managementGroups/mg-platform" = "/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001" }
    create_remediations          = false
    require_destination          = true
  }

  assert {
    condition     = azurerm_management_group_policy_assignment.sa_file_diag[0].identity[0].type == "SystemAssigned" && azurerm_management_group_policy_assignment.sa_file_diag[0].identity[0].identity_ids == null
    error_message = "With system_identity the assignment has no identity of its own."
  }
  assert {
    condition     = azurerm_management_group_policy_assignment.sa_file_diag[0].not_scopes == tolist(["/subscriptions/aaaaaaaa-0000-4000-8000-000000000002"])
    error_message = "Excluded subscriptions are not left out of the assignment."
  }
  assert {
    condition = alltrue([
      keys(azurerm_role_assignment.policy) == ["group"],
      azurerm_role_assignment.policy["group"].scope == "/providers/Microsoft.Management/managementGroups/mg-platform",
      azurerm_role_assignment.policy["group"].role_definition_id == "/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001",
      azurerm_role_assignment.policy["group"].principal_id == azurerm_management_group_policy_assignment.sa_file_diag[0].identity[0].principal_id,
    ])
    error_message = "The assignment's identity does not get the given role at the group, so it cannot write diagnostic settings."
  }
  assert {
    condition = alltrue([
      for grant in concat(values(azurerm_role_assignment.policy), values(azurerm_role_assignment.list_keys)) : contains(["/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001", "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"], grant.role_definition_id)
    ])
    error_message = "The assignment's identity gets a role other than the given ones, such as Monitoring Contributor."
  }
  assert {
    condition = alltrue([
      azurerm_role_assignment.list_keys["group"].scope == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send",
      azurerm_role_assignment.list_keys["group"].role_definition_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001",
      azurerm_role_assignment.list_keys["group"].principal_id == azurerm_management_group_policy_assignment.sa_file_diag[0].identity[0].principal_id,
    ])
    error_message = "The assignment's identity cannot list the keys of the authorization rule."
  }
  assert {
    condition     = length(azurerm_subscription_policy_remediation.sa_file_diag) == 0 && keys(output.remediations) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "With create_remediations = false the module still remediates, or does not hand each subscription's remediation to the caller."
  }
  assert {
    condition     = output.remediations["aaaaaaaa-0000-4000-8000-000000000002"] == { name = "remediate-sa-file-main", policy_assignment_id = azurerm_management_group_policy_assignment.sa_file_diag[0].id }
    error_message = "The handed-over remediation does not name the module's remediation and the assignment covering the subscription."
  }
  assert {
    condition = alltrue([
      contains(jsondecode(azurerm_policy_definition.sa_file_diag_eventhub.policy_rule).then.details.existenceCondition.allOf, { field = "Microsoft.Insights/diagnosticSettings/eventHubAuthorizationRuleId", equals = "[parameters('eventHubRuleId')]" }),
      contains(jsondecode(azurerm_policy_definition.sa_file_diag_eventhub.policy_rule).then.details.existenceCondition.allOf, { field = "Microsoft.Insights/diagnosticSettings/eventHubName", equals = "[parameters('eventHubName')]" }),
    ])
    error_message = "With require_destination a setting on another Event Hub still counts as compliant, so it is never re-pointed."
  }
  assert {
    condition     = jsondecode(azurerm_policy_definition.sa_file_diag_eventhub.policy_rule).then.details.roleDefinitionIds == ["/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001"]
    error_message = "The policy rule does not name the custom role its identity gets at the group, but Monitoring Contributor and Contributor."
  }
}

run "storage_file_system_identity_per_subscription" {
  command = plan

  module {
    source = "./modules/diagnostic-policy-sa-files"
  }

  variables {
    policy_identity_id           = null
    system_identity              = true
    list_keys_role_definition_id = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/2b2b0000-0000-4000-8000-000000000001"
    create_remediations          = false
    policy_role_definition_ids = {
      "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001" = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001"
      "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002" = "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000002"
    }
  }

  assert {
    condition     = azurerm_subscription_policy_assignment.sa_file_diag["aaaaaaaa-0000-4000-8000-000000000002"].identity[0].type == "SystemAssigned"
    error_message = "With system_identity an assignment has no identity of its own."
  }
  assert {
    condition = alltrue([
      keys(azurerm_role_assignment.policy) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"],
      azurerm_role_assignment.policy["aaaaaaaa-0000-4000-8000-000000000002"].scope == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002",
      azurerm_role_assignment.policy["aaaaaaaa-0000-4000-8000-000000000002"].role_definition_id == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000002/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000002",
    ])
    error_message = "Each assignment's identity does not get its subscription's role there, so it cannot write diagnostic settings."
  }
  assert {
    condition     = keys(azurerm_role_assignment.list_keys) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"] && azurerm_role_assignment.list_keys["aaaaaaaa-0000-4000-8000-000000000001"].scope == "/subscriptions/aaaaaaaa-0000-4000-8000-000000000001/resourceGroups/streamsec-ab12/providers/Microsoft.EventHub/namespaces/evhns-streamsec-main/authorizationRules/streamsec-send"
    error_message = "Each assignment's identity cannot list the keys of the authorization rule."
  }
  assert {
    condition     = length(azurerm_subscription_policy_remediation.sa_file_diag) == 0 && keys(output.remediations) == ["aaaaaaaa-0000-4000-8000-000000000001", "aaaaaaaa-0000-4000-8000-000000000002"]
    error_message = "With create_remediations = false the module still remediates, or does not hand each subscription's remediation to the caller."
  }
  assert {
    condition     = output.remediations["aaaaaaaa-0000-4000-8000-000000000002"] == { name = "remediate-sa-file-main", policy_assignment_id = azurerm_subscription_policy_assignment.sa_file_diag["aaaaaaaa-0000-4000-8000-000000000002"].id }
    error_message = "The handed-over remediation does not name the module's remediation and the assignment covering the subscription."
  }
  assert {
    condition     = jsondecode(azurerm_policy_definition.sa_file_diag_eventhub.policy_rule).then.details.roleDefinitionIds == ["/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000001", "/providers/Microsoft.Authorization/roleDefinitions/4d4d0000-0000-4000-8000-000000000002"]
    error_message = "The policy rule does not name each subscription's custom role, but Monitoring Contributor and Contributor."
  }
}

