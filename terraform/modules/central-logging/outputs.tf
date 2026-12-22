output "bucket_id" {
  description = "Full resource ID of the audit log bucket."
  value       = google_logging_project_bucket_config.audit.id
}

output "kms_key_id" {
  description = "Key that encrypts the audit log bucket."
  value       = google_kms_crypto_key.audit_logs.id
}

output "project_id" {
  description = "Logging project ID."
  value       = google_project.logging.project_id
}

output "project_number" {
  description = "Logging project number."
  value       = google_project.logging.number
}

output "sink_writer_identity" {
  description = "Service account the sink uses to write logs."
  value       = local.writer_identity
}
