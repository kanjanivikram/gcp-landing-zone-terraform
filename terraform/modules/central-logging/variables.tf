variable "billing_account" {
  description = "Billing account ID linked to the shared projects, in the form XXXXXX-XXXXXX-XXXXXX."
  type        = string
}

variable "deletion_protection" {
  description = "Block terraform destroy on the logging project."
  type        = bool
  default     = true
}

variable "enable_data_access_logs" {
  description = "Turn on Data Access audit logs (ADMIN_READ, DATA_READ, DATA_WRITE) for all services and route them to the central bucket."
  type        = bool
  default     = true
}

variable "folder_id" {
  description = "Folder that holds the logging project (folders/NNN)."
  type        = string
}

variable "kms_protection_level" {
  description = "HSM (FIPS 140-2 Level 3) or SOFTWARE."
  type        = string
  default     = "HSM"
}

variable "kms_rotation_period" {
  description = "Automatic rotation period for the key, in seconds with an s suffix."
  type        = string
  default     = "7776000s"
}

variable "labels" {
  description = "Labels for the project and key."
  type        = map(string)
  default     = {}
}

variable "location" {
  description = "Location of the bucket and key ring, for example us or us-central1."
  type        = string
  default     = "us"
}

variable "lock_bucket" {
  description = "Permanently lock the bucket's retention. This cannot be undone."
  type        = bool
  default     = false
}

variable "parent" {
  description = "Collect logs from everything under organizations/NNN or folders/NNN."
  type        = string
}

variable "project_prefix" {
  description = "Prefix for the logging project ID."
  type        = string
}

variable "retention_days" {
  description = "Days to keep audit logs."
  type        = number
  default     = 400
}
