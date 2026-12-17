resource "azuread_service_principal" "this" {
  count        = var.consented ? 0 : 1
  client_id    = var.app_id
  use_existing = true
}

data "azuread_service_principal" "consented" {
  count     = var.consented ? 1 : 0
  client_id = var.app_id
}
