resource "azuread_app_role_assignment" "graph" {
  for_each            = var.graph_app_roles
  app_role_id         = each.value
  principal_object_id = var.principal_object_id
  resource_object_id  = var.graph_object_id
}

resource "azurerm_role_assignment" "reader" {
  for_each             = toset(var.reader_scopes)
  scope                = each.value
  role_definition_name = "Reader"
  principal_id         = var.principal_object_id
  principal_type       = "ServicePrincipal"
}
