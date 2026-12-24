variable "access_policy_id" {
  description = "Existing access policy to reuse. Null creates one."
  type        = string
  default     = null
}

variable "accessible_services" {
  description = "Google APIs that networks inside the perimeter may call although the perimeter doesn't protect them."
  type        = list(string)
  default     = []
}

variable "dry_run" {
  description = "Log violations without blocking them."
  type        = bool
  default     = true
}

variable "log_sink" {
  description = "Central log sink that must reach the logging project inside the perimeter. Without it, an enforced perimeter blocks the organization's audit logs."
  type = object({
    writer_identity = string
    project_number  = string
  })
  default = null
}

variable "name_prefix" {
  description = "Prefix for the access policy and perimeter names."
  type        = string
}

variable "org_id" {
  description = "Numeric organization ID. Access policies always live in an organization."
  type        = string
}

variable "project_numbers" {
  description = "Projects inside the perimeter."
  type        = list(string)
}

variable "restricted_services" {
  description = "Google APIs protected by the perimeter."
  type        = list(string)
}

variable "scope_folder" {
  description = "Limit a new access policy to one folder (folders/NNN). Null covers the whole organization."
  type        = string
  default     = null
}

variable "trusted_identities" {
  description = "Users, groups or service accounts allowed through the perimeter from outside, such as the ones that run Terraform."
  type        = list(string)
  default     = []
}
