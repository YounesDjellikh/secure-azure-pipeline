variable "project" {
  description = "Short project name used in resource names"
  type        = string
  default     = "secureapi"
}

variable "environment" {
  description = "Environment name (dev, prod)"
  type        = string
  default     = "dev"
}

variable "location" {
  description = "Azure region"
  type        = string
  default     = "uksouth"
}

variable "kv_secrets_officer_object_id" {
  description = "Entra ID object ID of the person allowed to manage Key Vault secrets. Set explicitly so the role does not move to whichever identity runs Terraform (my user locally, the deploy identity in CD)."
  type        = string
  default     = "43012767-643a-4126-ae4f-136cbbd8ee53"
}

variable "alert_email" {
  description = "Email address for alerts. Supplied as TF_VAR_alert_email from a GitHub secret; never committed."
  type        = string
  sensitive   = true
}

variable "fault_injection" {
  description = "Game-day switch: when true the app's main endpoint returns HTTP 500 (see docs/runbook.md)"
  type        = bool
  default     = false
}

variable "image_tag" {
  description = "Tag of the secure-api image in the registry; also passed to the app as APP_VERSION"
  type        = string
  default     = "v1"
}
