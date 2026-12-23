variable "billing_account" {
  description = "Billing account for the CI/CD project. The apply identity may link new projects to it."
  type        = string
}

variable "branch" {
  description = "Only this branch can apply."
  type        = string
  default     = "main"
}

variable "deletion_protection" {
  description = "Block terraform destroy on the project and its state bucket."
  type        = bool
  default     = true
}

variable "environment" {
  description = "GitHub environment that apply jobs must run in. Add required reviewers to it on GitHub."
  type        = string
  default     = "production"
}

variable "folder_id" {
  description = "Folder that holds the CI/CD project (folders/NNN)."
  type        = string
}

variable "kms_protection_level" {
  description = "HSM (FIPS 140-2 Level 3) or SOFTWARE."
  type        = string
  default     = "HSM"
}

variable "kms_rotation_period" {
  description = "Automatic rotation period for the state key, in seconds with an s suffix."
  type        = string
  default     = "7776000s"
}

variable "labels" {
  description = "Labels for the project, key and bucket."
  type        = map(string)
  default     = {}
}

variable "location" {
  description = "Location of the state bucket and its key."
  type        = string
  default     = "us"
}

variable "org_id" {
  description = "Numeric organization ID."
  type        = string
}

variable "owner_id" {
  description = "Numeric GitHub owner ID: gh api users/OWNER --jq .id"
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.owner_id))
    error_message = "owner_id must be the numeric ID, not the name. Names can be reused by someone else."
  }
}

variable "parent" {
  description = "Where the landing zone lives: organizations/NNN or folders/NNN."
  type        = string
}

variable "project_prefix" {
  description = "Prefix for the CI/CD project ID."
  type        = string
}

variable "repository_id" {
  description = "Numeric GitHub repository ID: gh api repos/OWNER/REPO --jq .id"
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.repository_id))
    error_message = "repository_id must be the numeric ID, not the name. Names can be reused by someone else."
  }
}
