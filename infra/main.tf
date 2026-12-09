data "azurerm_client_config" "current" {}

locals {
  name_prefix = "${var.project}-${var.environment}"
  tags = {
    project     = var.project
    environment = var.environment
    managed_by  = "terraform"
  }
}

# ACR and Key Vault names must be unique across all of Azure, so add a short random suffix.
# It is stored in state, so it stays the same on every plan until the resource is destroyed.
resource "random_string" "suffix" {
  length  = 5
  special = false
  upper   = false
}

resource "azurerm_resource_group" "main" {
  name     = "rg-${local.name_prefix}"
  location = var.location
  tags     = local.tags
}

module "platform" {
  source = "./modules/platform"

  name_prefix         = local.name_prefix
  unique_suffix       = random_string.suffix.result
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  kv_admin_object_id  = data.azurerm_client_config.current.object_id
  tags                = local.tags
}
