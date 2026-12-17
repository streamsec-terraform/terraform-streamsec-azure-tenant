provider "azurerm" {
  subscription_id     = var.subscription_ids[0]
  storage_use_azuread = true
  features {}
}

provider "streamsec" {}

module "stream_security" {
  source = "../../"

  display_name     = var.display_name
  location         = var.location
  scope            = "subscriptions"
  subscription_ids = var.subscription_ids
}
