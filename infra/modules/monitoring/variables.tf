variable "name_prefix" {
  description = "Project and environment, e.g. secureapi-dev"
  type        = string
}

variable "resource_group_name" {
  description = "Resource group the monitoring resources go into"
  type        = string
}

variable "container_app_id" {
  description = "Container App to watch"
  type        = string
}

variable "alert_email" {
  description = "Email address that receives alerts"
  type        = string
  sensitive   = true
}

variable "tags" {
  description = "Tags applied to every resource"
  type        = map(string)
  default     = {}
}
