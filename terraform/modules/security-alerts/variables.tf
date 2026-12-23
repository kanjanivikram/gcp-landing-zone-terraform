variable "bucket_id" {
  description = "Central audit log bucket (projects/P/locations/L/buckets/B). Must be in the same project."
  type        = string

  validation {
    condition     = can(regex("^projects/[^/]+/locations/[^/]+/buckets/[^/]+$", var.bucket_id))
    error_message = "bucket_id must look like projects/P/locations/L/buckets/B."
  }
}

variable "email" {
  description = "Where alerts go. Use a group that someone watches."
  type        = string
}

variable "labels" {
  description = "Labels for the alert policies."
  type        = map(string)
  default     = {}
}

variable "project_id" {
  description = "Logging project that owns the audit log bucket."
  type        = string
}
