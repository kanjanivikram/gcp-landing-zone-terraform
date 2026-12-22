terraform {
  required_version = ">= 1.9"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 7.0"
    }
  }
}

provider "google" {
  # Org policy and folder APIs need a quota project when you use user credentials.
  billing_project       = var.quota_project
  user_project_override = true
}

variable "billing_account" {
  description = "Billing account ID for the shared logging project."
  type        = string
}

variable "allowed_customer_ids" {
  description = "Your Cloud Identity customer ID(s), for domain-restricted sharing."
  type        = list(string)
  default     = []
}

variable "folder_admin_group" {
  description = "Google group granted Folder Admin on the environment folders."
  type        = string
  default     = null
}

variable "org_id" {
  description = "Numeric organization ID."
  type        = string
}

variable "security_contact_email" {
  description = "Group email for Google Cloud security notifications."
  type        = string
  default     = null
}

variable "quota_project" {
  description = "Existing project used for API quota and billing of admin calls."
  type        = string
}

module "landing_zone" {
  source = "../.."

  org_id             = var.org_id
  billing_account    = var.billing_account
  project_prefix     = "demo"
  folder_admin_group = var.folder_admin_group
  allowed_locations  = ["in:us-locations"]

  # Regulated-industry settings. Review VPC-SC dry-run logs before enforcing,
  # and only lock the audit bucket in production: locking cannot be undone.
  allowed_customer_ids   = var.allowed_customer_ids
  security_contact_email = var.security_contact_email
  kms_protection_level   = "HSM"
  vpc_sc_dry_run         = true
  lock_audit_log_bucket  = false
}

output "folder_ids" {
  description = "Environment folders created by the landing zone."
  value       = module.landing_zone.folder_ids
}

output "logging_project_id" {
  description = "Shared logging project."
  value       = module.landing_zone.logging_project_id
}
