resource "azuread_service_principal" "this" {
  count     = var.consented ? 0 : 1
  client_id = var.app_id

  lifecycle {
    ignore_changes = [client_id]

    postcondition {
      condition     = self.client_id == var.app_id
      error_message = "The connection moved to a Stream Security workspace with another app, and this is the service principal of the previous one. Apply again with -replace='module.<name>.module.stream_app[0].azuread_service_principal.this[0]' to add the new app's."
    }
  }
}

data "azuread_service_principal" "consented" {
  count     = var.consented ? 1 : 0
  client_id = var.app_id
}

resource "terraform_data" "consented" {
  input = var.consented

  lifecycle {
    ignore_changes = [input]

    postcondition {
      condition     = self.input || !var.consented
      error_message = "stream_app_consented stays false, as Terraform added the service principal of Stream Security's app: turning it on would delete the service principal and every consent on it."
    }
  }

  depends_on = [azuread_service_principal.this, data.azuread_service_principal.consented]
}
