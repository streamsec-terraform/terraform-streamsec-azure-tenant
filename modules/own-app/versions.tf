terraform {
  required_version = ">= 1.7"

  required_providers {
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 2.53.1"
    }
    time = {
      source  = "hashicorp/time"
      version = ">= 0.11"
    }
  }
}
