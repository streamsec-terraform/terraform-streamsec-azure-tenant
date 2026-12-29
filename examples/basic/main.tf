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
}
