output "audit_log_bucket_id" {
  description = "Full resource ID of the central audit log bucket."
  value       = google_logging_project_bucket_config.audit.id
}

output "audit_sink_writer_identity" {
  description = "Service account the organization sink uses to write logs."
  value       = google_logging_organization_sink.audit.writer_identity
}

output "enforced_org_policies" {
  description = "Organization policy constraints enforced by this module."
  value = concat(
    sort(tolist(var.boolean_org_policies)),
    length(var.allowed_locations) > 0 ? ["gcp.resourceLocations"] : [],
  )
}

output "folder_ids" {
  description = "Map of environment folder name to folder resource name (folders/NNN)."
  value       = { for name, folder in google_folder.environment : name => folder.name }
}

output "logging_project_id" {
  description = "Project ID of the shared logging project."
  value       = google_project.logging.project_id
}
