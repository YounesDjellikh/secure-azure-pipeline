output "resource_group_name" {
  value = azurerm_resource_group.main.name
}

output "acr_login_server" {
  value = module.platform.acr_login_server
}

output "key_vault_name" {
  value = module.platform.key_vault_name
}

output "key_vault_uri" {
  value = module.platform.key_vault_uri
}

output "log_analytics_workspace_id" {
  value = module.platform.log_analytics_workspace_id
}

output "app_url" {
  value = module.app.url
}

output "container_app_name" {
  value = module.app.container_app_name
}

# Read by the PR pipeline so its plan uses the image that is deployed now.
output "image_tag" {
  value = var.image_tag
}
