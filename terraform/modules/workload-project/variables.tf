variable "apis" {
  description = "Google APIs to turn on."
  type        = set(string)
  default     = []
}

variable "attach_shared_vpc" {
  description = "Connect the project to the Shared VPC in shared_vpc_host_project_id."
  type        = bool
  default     = false
}

variable "billing_account" {
  description = "Billing account ID for the project and its budget."
  type        = string
}

variable "deletion_protection" {
  description = "Block terraform destroy on the project."
  type        = bool
  default     = true
}

variable "folder_id" {
  description = "Environment folder that holds the project (folders/NNN)."
  type        = string
}

variable "labels" {
  description = "Labels for the project, for example owner and cost center."
  type        = map(string)
  default     = {}
}

variable "monthly_budget" {
  description = "Monthly budget in whole units of the billing account's currency. Alerts go to the billing admins at 50, 90 and 100 percent. Null skips it."
  type        = number
  default     = null
}

variable "name" {
  description = "Project name. The project ID adds a random suffix."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,24}$", var.name))
    error_message = "Use 3-25 lowercase letters, digits or hyphens, starting with a letter. The ID adds 5 characters and can't be longer than 30."
  }
}

variable "shared_vpc_host_project_id" {
  description = "Shared VPC host project. Needed when attach_shared_vpc is true."
  type        = string
  default     = null
}
