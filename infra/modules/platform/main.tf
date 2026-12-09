# Container registry for the app image. Basic tier is enough for one image.
# Admin user is off: pulls and pushes use Entra ID identities, not a shared password.
resource "azurerm_container_registry" "acr" {
  name                = "acr${replace(var.name_prefix, "-", "")}${var.unique_suffix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = "Basic"
  admin_enabled       = false
  tags                = var.tags
}

# Central place for container logs and metrics.
# daily_quota_gb caps ingestion so a noisy app cannot run up the bill.
resource "azurerm_log_analytics_workspace" "law" {
  name                = "log-${var.name_prefix}"
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = "PerGB2018"
  retention_in_days   = 30
  daily_quota_gb      = 0.5
  tags                = var.tags
}

# Secrets store. Access is controlled with Azure RBAC rather than vault access policies.
# Purge protection is off and retention is short so the dev vault can be destroyed and rebuilt.
resource "azurerm_key_vault" "kv" {
  name                       = "kv-${var.name_prefix}-${var.unique_suffix}"
  resource_group_name        = var.resource_group_name
  location                   = var.location
  tenant_id                  = var.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  purge_protection_enabled   = false
  soft_delete_retention_days = 7
  tags                       = var.tags
}

# Least privilege: manage secrets only, not keys, certificates or the vault itself.
resource "azurerm_role_assignment" "kv_secrets_officer" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = var.kv_admin_object_id
}
