terraform {
  required_providers {
    streamsec = {
      source = "streamsec-terraform/streamsec"
    }
    azapi = {
      source = "azure/azapi"
    }
    azuread = {
      source = "hashicorp/azuread"
    }
    azurerm = {
      source = "hashicorp/azurerm"
    }
  }
}

variable "display_name" {
  type = string
}

variable "location" {
  type = string
}

resource "azurerm_eventhub_namespace" "corp" {
  name                = "evhns-corp"
  location            = var.location
  resource_group_name = "rg-hub"
  sku                 = "Standard"
}

resource "azurerm_eventhub" "corp" {
  name              = "corp-events"
  namespace_id      = azurerm_eventhub_namespace.corp.id
  partition_count   = 1
  message_retention = 1
}

resource "azurerm_user_assigned_identity" "policy" {
  name                = "id-policy"
  location            = var.location
  resource_group_name = "rg-hub"
}

module "streamsec" {
  source = "../.."

  display_name   = var.display_name
  location       = var.location
  realtime       = "own"
  own_hub        = { namespace_id = azurerm_eventhub_namespace.corp.id, name = azurerm_eventhub.corp.name }
  key_vault_logs = true
}

module "key_vault_logs_1x" {
  source = "../../modules/diagnostic-policy-kv"

  subscriptions                            = ["aaaaaaaa-0000-4000-8000-000000000001"]
  location                                 = var.location
  region_key                               = "main"
  eventhub_namespace_authorization_rule_id = "${azurerm_eventhub_namespace.corp.id}/authorizationRules/RootManageSharedAccessKey"
  eventhub_name                            = azurerm_eventhub.corp.name
  policy_identity_id                       = azurerm_user_assigned_identity.policy.id
}
