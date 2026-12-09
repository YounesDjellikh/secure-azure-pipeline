variable "name_prefix" {
  description = "Project and environment, e.g. secureapi-dev"
  type        = string
}

variable "unique_suffix" {
  description = "Short random suffix for names that must be globally unique (ACR, Key Vault)"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group the platform resources go into"
  type        = string
}

variable "tenant_id" {
  description = "Entra ID tenant that owns the Key Vault"
  type        = string
}

variable "kv_admin_object_id" {
  description = "Object ID allowed to manage Key Vault secrets"
  type        = string
}

variable "tags" {
  description = "Tags applied to every resource"
  type        = map(string)
  default     = {}
}
