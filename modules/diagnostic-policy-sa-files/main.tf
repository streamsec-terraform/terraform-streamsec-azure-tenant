################################################################################
# Storage Account File Services Diagnostic Policy (Custom)
#
# No built-in Azure policy exists for SA file diagnostics to Event Hub.
# This creates a custom policy definition and assigns it.
# Enforces StorageRead, StorageWrite, StorageDelete logging to Event Hub.
################################################################################

locals {
  subscriptions = {
    for sub in var.subscriptions : sub => "/subscriptions/${sub}"
  }

  remediation_name = "remediate-sa-file-${var.region_key}"
  remediation_assignment_ids = {
    for key in keys(local.subscriptions) : key => var.management_group_id == null ? azurerm_subscription_policy_assignment.sa_file_diag[key].id : azurerm_management_group_policy_assignment.sa_file_diag[0].id
  }

  policy      = jsondecode(file("${path.module}/sa_file_policy.json"))
  policy_then = local.policy.policyRule.then
  policy_rule = merge(local.policy.policyRule, {
    then = merge(local.policy_then, {
      details = merge(
        local.policy_then.details,
        var.require_destination ? {
          existenceCondition = {
            allOf = concat(local.policy_then.details.existenceCondition.allOf, [
              { field = "Microsoft.Insights/diagnosticSettings/eventHubAuthorizationRuleId", equals = "[parameters('eventHubRuleId')]" },
              { field = "Microsoft.Insights/diagnosticSettings/eventHubName", equals = "[parameters('eventHubName')]" },
            ])
          }
        } : {},
        var.system_identity ? {
          roleDefinitionIds = [for scope in values(local.assignment_scopes) : "/providers/Microsoft.Authorization/roleDefinitions/${basename(var.policy_role_definition_ids[scope])}"]
        } : {},
      )
    })
  })

  assignment_scopes = var.management_group_id == null ? local.subscriptions : { group = var.management_group_id }
  assignment_principal_ids = var.system_identity ? (
    var.management_group_id == null
    ? { for key, assignment in azurerm_subscription_policy_assignment.sa_file_diag : key => assignment.identity[0].principal_id }
    : { group = azurerm_management_group_policy_assignment.sa_file_diag[0].identity[0].principal_id }
  ) : {}

  assignment_parameters = jsonencode({
    eventHubRuleId = {
      value = var.eventhub_namespace_authorization_rule_id
    }
    eventHubName = {
      value = var.eventhub_name
    }
    eventHubLocation = {
      value = var.location
    }
    profileName = {
      value = "${var.diagnostic_setting_name}-sa-files-${var.region_key}"
    }
  })
}

resource "azurerm_policy_definition" "sa_file_diag_eventhub" {
  name         = "ss-sa-file-diag-eh-${var.region_key}"
  display_name = "Stream Security - Deploy diagnostic settings for Storage Account file services to Event Hub (${var.region_key})"
  description  = "Deploys diagnostic settings for Storage Account file services to stream StorageRead, StorageWrite, and StorageDelete logs to a regional Event Hub."
  policy_type  = "Custom"
  mode         = "All"

  management_group_id = var.management_group_id

  metadata = jsonencode({ category = "Storage" })

  policy_rule = jsonencode(local.policy_rule)
  parameters  = jsonencode(jsondecode(file("${path.module}/sa_file_policy.json")).parameters)
}

resource "azurerm_subscription_policy_assignment" "sa_file_diag" {
  for_each = var.management_group_id == null ? local.subscriptions : {}

  name                 = "ss-sa-file-${var.region_key}"
  display_name         = "Stream Security - Storage Account file diagnostics to Event Hub (${var.region_key})"
  subscription_id      = each.value
  policy_definition_id = azurerm_policy_definition.sa_file_diag_eventhub.id
  location             = var.location

  parameters = local.assignment_parameters

  identity {
    type         = var.system_identity ? "SystemAssigned" : "UserAssigned"
    identity_ids = var.system_identity ? null : [var.policy_identity_id]
  }
}

resource "azurerm_management_group_policy_assignment" "sa_file_diag" {
  count = var.management_group_id == null ? 0 : 1

  name                 = "ss-sa-file-${var.region_key}"
  display_name         = "Stream Security - Storage Account file diagnostics to Event Hub (${var.region_key})"
  management_group_id  = var.management_group_id
  not_scopes           = [for id in var.excluded_subscription_ids : "/subscriptions/${id}"]
  policy_definition_id = azurerm_policy_definition.sa_file_diag_eventhub.id
  location             = var.location

  parameters = local.assignment_parameters

  identity {
    type         = var.system_identity ? "SystemAssigned" : "UserAssigned"
    identity_ids = var.system_identity ? null : [var.policy_identity_id]
  }
}

resource "azurerm_role_assignment" "policy" {
  for_each           = var.system_identity ? local.assignment_scopes : {}
  scope              = each.value
  role_definition_id = var.policy_role_definition_ids[each.value]
  principal_id       = local.assignment_principal_ids[each.key]
  principal_type     = "ServicePrincipal"
}

resource "azurerm_role_assignment" "list_keys" {
  for_each           = var.system_identity ? local.assignment_scopes : {}
  scope              = var.eventhub_namespace_authorization_rule_id
  role_definition_id = var.list_keys_role_definition_id
  principal_id       = local.assignment_principal_ids[each.key]
  principal_type     = "ServicePrincipal"
}

resource "azurerm_subscription_policy_remediation" "sa_file_diag" {
  for_each = var.create_remediations ? local.subscriptions : {}

  name                    = local.remediation_name
  subscription_id         = each.value
  policy_assignment_id    = local.remediation_assignment_ids[each.key]
  resource_discovery_mode = "ReEvaluateCompliance"

  depends_on = [azurerm_role_assignment.policy, azurerm_role_assignment.list_keys]
}
