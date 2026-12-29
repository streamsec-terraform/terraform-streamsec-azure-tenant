provider "azurerm" {
  subscription_id     = var.subscription_id
  storage_use_azuread = true
  features {}
}

provider "streamsec" {}

module "stream_security" {
  source = "../../"

  display_name              = var.display_name
  location                  = var.location
  excluded_subscription_ids = var.excluded_subscription_ids

  entra_logs = {
    categories = ["NonInteractiveUserSignInLogs", "ServicePrincipalSignInLogs", "RiskyUsers"]
  }

  key_vault_logs    = true
  storage_blob_logs = true

  flow_logs = {
    storage_account_name                = var.flow_logs_storage_account_name
    storage_account_resource_group_name = var.flow_logs_storage_account_resource_group_name
  }
}

module "volume_scanner" {
  source = "../../modules/volume-scanner"

  account_id  = module.stream_security.connection_id
  customer_id = var.workspace_id
  location    = var.location
}
