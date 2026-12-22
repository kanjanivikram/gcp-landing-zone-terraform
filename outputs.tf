output "access_policy_id" {
  description = "Access Context Manager policy ID used for VPC Service Controls (empty when disabled)."
  value       = var.enable_vpc_service_controls ? local.access_policy_id : ""
}

output "audit_log_bucket_id" {
  description = "Full resource ID of the central audit log bucket."
  value       = google_logging_project_bucket_config.audit.id
}

output "audit_log_kms_key_id" {
  description = "Customer-managed key that encrypts the audit log bucket."
  value       = google_kms_crypto_key.audit_logs.id
}

output "audit_sink_writer_identity" {
  description = "Service account the organization sink uses to write logs."
  value       = google_logging_organization_sink.audit.writer_identity
}

output "enforced_org_policies" {
  description = "Organization policy constraints enforced by this module."
  value = sort(concat(
    tolist(var.boolean_org_policies),
    ["compute.vmExternalIpAccess"],
    length(var.allowed_locations) > 0 ? ["gcp.resourceLocations"] : [],
    length(var.allowed_customer_ids) > 0 ? ["iam.allowedPolicyMemberDomains"] : [],
    length(var.cmek_required_services) > 0 ? ["gcp.restrictNonCmekServices"] : [],
  ))
}

output "folder_ids" {
  description = "Map of environment folder name to folder resource name (folders/NNN)."
  value       = { for name, folder in google_folder.environment : name => folder.name }
}

output "logging_project_id" {
  description = "Project ID of the shared logging project."
  value       = google_project.logging.project_id
}

output "service_perimeter_name" {
  description = "Resource name of the VPC Service Controls perimeter (empty when disabled)."
  value       = try(google_access_context_manager_service_perimeter.regulated[0].name, "")
}
