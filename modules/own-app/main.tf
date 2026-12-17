locals {
  create = var.client_id == null
}

resource "azuread_application_registration" "this" {
  count            = local.create ? 1 : 0
  display_name     = var.display_name
  sign_in_audience = "AzureADMyOrg"
}

resource "azuread_application_api_access" "graph" {
  count          = local.create ? 1 : 0
  application_id = azuread_application_registration.this[0].id
  api_client_id  = var.graph_client_id
  role_ids       = values(var.graph_app_roles)
}

resource "azuread_service_principal" "this" {
  count     = local.create ? 1 : 0
  client_id = azuread_application_registration.this[0].client_id
}

data "azuread_service_principal" "existing" {
  count     = local.create ? 0 : 1
  client_id = var.client_id
}

resource "time_rotating" "secret" {
  count         = local.create ? 1 : 0
  rotation_days = var.rotation_days
}

resource "azuread_application_password" "this" {
  count          = local.create ? 1 : 0
  application_id = azuread_application_registration.this[0].id
  display_name   = var.display_name
  rotate_when_changed = {
    rotation = time_rotating.secret[0].id
  }

  lifecycle {
    create_before_destroy = true
  }
}
