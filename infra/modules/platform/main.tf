# Container registry for the app image. Basic tier is enough for one image.
# Admin user is off: pulls and pushes use Entra ID identities, not a shared password.
# Accepted Checkov findings are explained inline and listed in docs/security-exceptions.md.
resource "azurerm_container_registry" "acr" {
  #checkov:skip=CKV_AZURE_139:Private networking needs Premium SKU and a VNet; access requires Entra ID auth (admin user disabled). Planned improvement.
  #checkov:skip=CKV_AZURE_163:Defender for Containers is a paid add-on; compensating control - Trivy gates every image in CI.
  #checkov:skip=CKV_AZURE_164:Content trust is Premium-only; Basic SKU chosen for cost in a single-region dev environment.
  #checkov:skip=CKV_AZURE_165:Geo-replication is Premium-only and not needed for a single-region dev environment.
  #checkov:skip=CKV_AZURE_166:Quarantine is Premium-only; compensating control - Trivy gates every image in CI.
  #checkov:skip=CKV_AZURE_167:Retention policy is Premium-only; the dev registry is destroyed after each session.
  #checkov:skip=CKV_AZURE_233:Zone redundancy is Premium-only and not needed for a dev environment.
  #checkov:skip=CKV_AZURE_237:Dedicated data endpoints are Premium-only and not needed for a dev environment.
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
# Purge protection is on: a deleted vault is kept for 7 days and cannot be purged early,
# even by an admin. The random name suffix means a rebuild never clashes with a deleted vault.
resource "azurerm_key_vault" "kv" {
  #checkov:skip=CKV_AZURE_109:No VNet in this dev environment; access is Entra ID + RBAC only. Network rules planned with private endpoints.
  #checkov:skip=CKV_AZURE_189:Public network access stays on until a VNet and private endpoint exist; access is Entra ID + RBAC only.
  #checkov:skip=CKV2_AZURE_32:Private endpoint needs a VNet and private DNS zone; planned improvement.
  name                       = "kv-${var.name_prefix}-${var.unique_suffix}"
  resource_group_name        = var.resource_group_name
  location                   = var.location
  tenant_id                  = var.tenant_id
  sku_name                   = "standard"
  rbac_authorization_enabled = true
  purge_protection_enabled   = true
  soft_delete_retention_days = 7
  tags                       = var.tags
}

# Least privilege: manage secrets only, not keys, certificates or the vault itself.
resource "azurerm_role_assignment" "kv_secrets_officer" {
  scope                = azurerm_key_vault.kv.id
  role_definition_name = "Key Vault Secrets Officer"
  principal_id         = var.kv_admin_object_id
}
