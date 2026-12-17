provider "azurerm" {
  subscription_id     = var.subscription_id
  storage_use_azuread = true
  features {}
}

provider "streamsec" {}

module "stream_security" {
  source = "../../"

  display_name = var.display_name
  location     = var.location
  regions      = var.regions

  key_vault_logs    = true
  storage_blob_logs = true
  storage_file_logs = true
}
