variable "name_prefix" {
  description = "Project and environment, e.g. secureapi-dev"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group the app resources go into"
  type        = string
}

variable "log_analytics_workspace_id" {
  description = "Workspace that receives the container logs"
  type        = string
}

variable "acr_id" {
  description = "Container registry resource ID (scope for the AcrPull role)"
  type        = string
}

variable "acr_login_server" {
  description = "Registry host name, e.g. myregistry.azurecr.io"
  type        = string
}

variable "container_image" {
  description = "Full image reference to run, including tag"
  type        = string
}

variable "app_version" {
  description = "Version string passed to the app as APP_VERSION"
  type        = string
}

variable "app_environment" {
  description = "Environment name passed to the app as APP_ENV"
  type        = string
}

variable "fault_injection" {
  description = "Game-day switch: when true the app's main endpoint returns HTTP 500"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to every resource"
  type        = map(string)
  default     = {}
}
