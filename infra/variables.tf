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

variable "image_tag" {
  description = "Tag of the secure-api image in the registry; also passed to the app as APP_VERSION"
  type        = string
  default     = "v1"
}
