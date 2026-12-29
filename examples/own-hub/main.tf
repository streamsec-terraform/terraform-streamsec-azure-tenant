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
  realtime     = "own"

  own_hub = {
    namespace_id = var.own_hub_namespace_id
    name         = var.own_hub_name
  }

  entra_logs = {
    from_own_hub = true
  }
}
