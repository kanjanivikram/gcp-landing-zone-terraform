variable "allowed_locations" {
  description = "Values for the gcp.resourceLocations org policy, for example [\"in:us-locations\"]. Leave empty to skip the policy."
  type        = list(string)
  default     = ["in:us-locations"]
}

variable "audit_log_retention_days" {
  description = "How many days the central audit log bucket keeps logs."
  type        = number
  default     = 365

  validation {
    condition     = var.audit_log_retention_days >= 1 && var.audit_log_retention_days <= 3650
    error_message = "Retention must be between 1 and 3650 days."
  }
}

variable "billing_account" {
  description = "Billing account ID linked to the shared projects, in the form XXXXXX-XXXXXX-XXXXXX."
  type        = string
}

variable "boolean_org_policies" {
  description = "Boolean organization policy constraints to enforce at the organization level."
  type        = set(string)
  default = [
    "compute.requireOsLogin",
    "compute.skipDefaultNetworkCreation",
    "iam.automaticIamGrantsForDefaultServiceAccounts",
    "iam.disableServiceAccountKeyCreation",
    "sql.restrictPublicIp",
    "storage.uniformBucketLevelAccess",
  ]
}

variable "environment_folders" {
  description = "Names of the top-level environment folders to create under the organization."
  type        = set(string)
  default     = ["common", "development", "nonproduction", "production"]

  validation {
    condition     = contains(var.environment_folders, "common")
    error_message = "environment_folders must include \"common\"; the shared logging project lives there."
  }
}

variable "folder_admin_group" {
  description = "Google group email granted Folder Admin on every environment folder. Leave null to skip."
  type        = string
  default     = null
}

variable "log_location" {
  description = "Location of the central audit log bucket, for example \"us\" or \"us-central1\"."
  type        = string
  default     = "us"
}

variable "org_id" {
  description = "Numeric ID of the Google Cloud organization."
  type        = string

  validation {
    condition     = can(regex("^[0-9]+$", var.org_id))
    error_message = "org_id must be the numeric organization ID."
  }
}

variable "project_prefix" {
  description = "Short prefix for shared project IDs, for example \"acme\"."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,14}$", var.project_prefix))
    error_message = "Use 2-15 lowercase letters, digits or hyphens, starting with a letter."
  }
}
