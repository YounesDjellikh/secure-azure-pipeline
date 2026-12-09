terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
    time = {
      source  = "hashicorp/time"
      version = "~> 0.12"
    }
  }

  backend "azurerm" {}
}

provider "azurerm" {
  features {
    key_vault {
      # Purge protection is on, so a deleted vault cannot be purged; leave it soft-deleted.
      purge_soft_delete_on_destroy = false
    }
  }

  # The CI identity is Reader-only and cannot register Azure resource providers.
  # The providers this project needs are registered once, by hand.
  resource_provider_registrations = "none"
}
