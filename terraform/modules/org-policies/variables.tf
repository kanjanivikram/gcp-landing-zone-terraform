variable "allowed_customer_ids" {
  description = "Cloud Identity customer IDs (for example C0abc1234) allowed in IAM policies via iam.allowedPolicyMemberDomains. Empty skips the policy."
  type        = list(string)
  default     = []
}

variable "allowed_locations" {
  description = "Values for the gcp.resourceLocations org policy, for example [\"in:us-locations\"]. Leave empty to skip the policy."
  type        = list(string)
}

variable "boolean_constraints" {
  description = "Boolean constraints to enforce."
  type        = set(string)
}

variable "cmek_required_services" {
  description = "Services that must use CMEK (gcp.restrictNonCmekServices). Recommended for regulated orgs: bigquery, storage, aiplatform, container, sqladmin, compute. Empty skips the policy."
  type        = list(string)
  default     = []
}

variable "parent" {
  description = "Where to set the policies: organizations/NNN or folders/NNN."
  type        = string
}
