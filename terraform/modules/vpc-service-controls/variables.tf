variable "access_policy_id" {
  description = "Existing access policy to reuse. Null creates one."
  type        = string
  default     = null
}

variable "dry_run" {
  description = "Log violations without blocking them."
  type        = bool
  default     = true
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
