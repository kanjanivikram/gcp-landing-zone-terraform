variable "allowed_customer_ids" {
  description = "Your Cloud Identity customer ID(s), for domain-restricted sharing. Empty skips that policy."
  type        = list(string)
  default     = []
}

variable "billing_account" {
  description = "Billing account ID for the shared logging project."
  type        = string
}

variable "folder_admin_group" {
  description = "Google group granted Folder Admin on the environment folders."
  type        = string
  default     = null
}

variable "kms_protection_level" {
  description = "HSM for real environments. SOFTWARE costs less and is fine for a quick test."
  type        = string
  default     = "HSM"
}

variable "org_id" {
  description = "Numeric organization ID."
  type        = string
}

variable "parent_folder_id" {
  description = "Numeric ID of the test folder that holds this landing zone."
  type        = string
}

variable "project_prefix" {
  description = "Prefix for the logging project ID. It can't be demo: Google Cloud reserves project IDs that start with demo-."
  type        = string
  default     = "sbx-lz"
}

variable "quota_project" {
  description = "Existing project used for API quota and billing of admin calls."
  type        = string
}

variable "security_contact_email" {
  description = "Group email for Google Cloud security notifications."
  type        = string
  default     = null
}

variable "vpc_sc_project_numbers" {
  description = "Project numbers of workloads to put inside the perimeter. They must sit under the test folder."
  type        = list(string)
  default     = []
}
