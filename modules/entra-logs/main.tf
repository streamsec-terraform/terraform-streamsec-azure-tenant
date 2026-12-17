locals {
  monitoring_reader_role_id = "43d0d8ad-25c7-4714-9337-8ba259a9fe05"
}

resource "azurerm_monitor_aad_diagnostic_setting" "this" {
  count                          = var.eventhub == null ? 0 : 1
  name                           = "streamsec-entra"
  eventhub_name                  = var.eventhub.name
  eventhub_authorization_rule_id = var.eventhub.authorization_rule_id

  dynamic "enabled_log" {
    for_each = var.categories
    content {
      category = enabled_log.value
    }
  }
}

resource "azurerm_role_assignment" "monitoring_reader" {
  name               = uuidv5("url", "${var.principal_object_id}/${local.monitoring_reader_role_id}/providers/microsoft.aadiam")
  scope              = "/providers/microsoft.aadiam"
  role_definition_id = "/providers/Microsoft.Authorization/roleDefinitions/${local.monitoring_reader_role_id}"
  principal_id       = var.principal_object_id
  principal_type     = "ServicePrincipal"
}
