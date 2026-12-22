output "access_policy_id" {
  description = "Access Context Manager policy ID used for VPC Service Controls (empty when disabled)."
  value       = try(module.vpc_service_controls[0].access_policy_id, "")
}

output "audit_log_bucket_id" {
  description = "Full resource ID of the central audit log bucket."
  value       = module.central_logging.bucket_id
}

output "audit_log_kms_key_id" {
  description = "Customer-managed key that encrypts the audit log bucket."
  value       = module.central_logging.kms_key_id
}

output "audit_sink_writer_identity" {
  description = "Service account the sink uses to write logs."
  value       = module.central_logging.sink_writer_identity
}

output "enforced_org_policies" {
  description = "Organization policy constraints enforced by this module."
  value       = module.org_policies.constraints
}

output "folder_ids" {
  description = "Map of environment folder name to folder resource name (folders/NNN)."
  value       = module.folders.ids
}

output "logging_project_id" {
  description = "Project ID of the shared logging project."
  value       = module.central_logging.project_id
}

output "service_perimeter_name" {
  description = "Resource name of the VPC Service Controls perimeter (empty when disabled)."
  value       = try(module.vpc_service_controls[0].perimeter_name, "")
}
