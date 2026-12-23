variable "billing_account" {
  description = "Billing account ID for the host project."
  type        = string
}

variable "deletion_protection" {
  description = "Block terraform destroy on the host project."
  type        = bool
  default     = true
}

variable "folder_id" {
  description = "Folder that holds the host project (folders/NNN)."
  type        = string
}

variable "labels" {
  description = "Labels for the project and DNS zones."
  type        = map(string)
  default     = {}
}

variable "project_prefix" {
  description = "Prefix for the host project ID."
  type        = string
}

variable "subnets" {
  description = "Subnets to create, keyed by name. Secondary ranges are for GKE Pods and Services."
  type = map(object({
    region           = string
    cidr             = string
    secondary_ranges = optional(map(string), {})
  }))
  default = {}

  validation {
    condition     = alltrue([for s in var.subnets : can(cidrhost(s.cidr, 0))])
    error_message = "Every subnet needs a valid CIDR range, for example 10.0.0.0/20."
  }
}
