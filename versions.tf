terraform {
  required_version = ">= 1.7"

  required_providers {
    streamsec = {
      source  = "streamsec-terraform/streamsec"
      version = ">= 1.17.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 2.53.1"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.23"
    }
    azapi = {
      source  = "azure/azapi"
      version = ">= 2.0"
    }
  }
}
