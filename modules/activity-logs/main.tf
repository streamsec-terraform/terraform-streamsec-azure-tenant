locals {
  template        = jsondecode(file("${path.module}/policy.json"))
  definition      = one([for resource in local.template.resources : resource.properties if resource.type == "Microsoft.Authorization/policyDefinitions"])
  assignment      = one([for resource in local.template.resources : resource.properties if resource.type == "Microsoft.Authorization/policyAssignments"])
  role_definition = one([for resource in local.template.resources : resource.properties if resource.type == "Microsoft.Authorization/roleDefinitions"])

  policy_rule = replace(
    replace(
      replace(
        jsonencode(local.definition.policyRule),
        "\"[parameters('location')]\"",
        jsonencode(var.location),
      ),
      "\"[concat('streamsec-activity-', parameters('shortId'))]\"",
      jsonencode("streamsec-activity-${var.short_id}"),
    ),
    "\"[[",
    "\"[",
  )

  remediated = merge([
    for group, subscription_ids in var.management_groups : {
      for subscription_id in subscription_ids : subscription_id => group
      if !contains(lookup(var.excluded_subscription_ids, group, []), subscription_id)
    }
  ]...)
}

resource "azurerm_role_definition" "policy" {
  for_each    = var.management_groups
  name        = "Stream Security activity-log policy ${var.short_id} ${each.key}"
  description = local.role_definition.description
  scope       = "/providers/Microsoft.Management/managementGroups/${each.key}"

  permissions {
    actions = one(local.role_definition.permissions).actions
  }

  assignable_scopes = ["/providers/Microsoft.Management/managementGroups/${each.key}"]
}

resource "azurerm_policy_definition" "this" {
  for_each            = var.management_groups
  name                = "streamsec-send-activity-logs-${var.short_id}"
  management_group_id = "/providers/Microsoft.Management/managementGroups/${each.key}"
  policy_type         = local.definition.policyType
  mode                = local.definition.mode
  display_name        = local.definition.displayName
  description         = local.definition.description
  metadata            = jsonencode(local.definition.metadata)
  parameters          = jsonencode(local.definition.parameters)
  policy_rule = replace(
    local.policy_rule,
    "\"[concat('/providers/Microsoft.Authorization/roleDefinitions/', variables('policyRoleId'))]\"",
    jsonencode("/providers/Microsoft.Authorization/roleDefinitions/${azurerm_role_definition.policy[each.key].role_definition_id}"),
  )
}

resource "azurerm_management_group_policy_assignment" "this" {
  for_each             = var.management_groups
  name                 = "streamsec-${var.short_id}"
  display_name         = local.assignment.displayName
  management_group_id  = azurerm_policy_definition.this[each.key].management_group_id
  policy_definition_id = azurerm_policy_definition.this[each.key].id
  location             = var.location
  not_scopes           = [for subscription_id in lookup(var.excluded_subscription_ids, each.key, []) : "/subscriptions/${subscription_id}"]

  parameters = jsonencode({
    eventHubAuthorizationRuleId = {
      value = var.eventhub_authorization_rule_id
    }
    eventHubName = {
      value = var.eventhub_name
    }
  })

  identity {
    type = "SystemAssigned"
  }
}

resource "azurerm_role_assignment" "policy" {
  for_each           = var.management_groups
  scope              = azurerm_management_group_policy_assignment.this[each.key].management_group_id
  role_definition_id = "/providers/Microsoft.Authorization/roleDefinitions/${azurerm_role_definition.policy[each.key].role_definition_id}"
  principal_id       = azurerm_management_group_policy_assignment.this[each.key].identity[0].principal_id
  principal_type     = "ServicePrincipal"
}

resource "azurerm_role_assignment" "list_keys" {
  for_each           = var.management_groups
  scope              = var.eventhub_authorization_rule_id
  role_definition_id = var.list_keys_role_definition_id
  principal_id       = azurerm_management_group_policy_assignment.this[each.key].identity[0].principal_id
  principal_type     = "ServicePrincipal"
}

resource "azapi_resource_action" "remediation" {
  for_each    = local.remediated
  type        = "Microsoft.PolicyInsights/remediations@2021-10-01"
  resource_id = "/subscriptions/${each.key}/providers/Microsoft.PolicyInsights/remediations/streamsec-${var.short_id}-activity"
  method      = "PUT"
  when        = "apply"

  body = {
    properties = {
      policyAssignmentId    = azurerm_management_group_policy_assignment.this[each.value].id
      resourceDiscoveryMode = "ReEvaluateCompliance"
    }
  }

  lifecycle {
    ignore_changes = [body]
  }

  depends_on = [azurerm_role_assignment.policy, azurerm_role_assignment.list_keys]
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  for_each                       = toset(var.subscription_ids)
  name                           = "streamsec-activity-${var.short_id}"
  target_resource_id             = "/subscriptions/${each.key}"
  eventhub_name                  = var.eventhub_name
  eventhub_authorization_rule_id = var.eventhub_authorization_rule_id

  enabled_log {
    category = "Administrative"
  }
}
