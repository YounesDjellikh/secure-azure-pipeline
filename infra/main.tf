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
  kv_admin_object_id  = var.kv_secrets_officer_object_id
  tags                = local.tags
}

module "app" {
  source = "./modules/app"

  name_prefix                = local.name_prefix
  location                   = azurerm_resource_group.main.location
  resource_group_name        = azurerm_resource_group.main.name
  log_analytics_workspace_id = module.platform.log_analytics_workspace_id
  acr_id                     = module.platform.acr_id
  acr_login_server           = module.platform.acr_login_server
  container_image            = "${module.platform.acr_login_server}/secure-api:${var.image_tag}"
  app_version                = var.image_tag
  app_environment            = var.environment
  fault_injection            = var.fault_injection
  tags                       = local.tags
}

module "monitoring" {
  source = "./modules/monitoring"

  name_prefix         = local.name_prefix
  resource_group_name = azurerm_resource_group.main.name
  container_app_id    = module.app.container_app_id
  alert_email         = var.alert_email
  tags                = local.tags
}
