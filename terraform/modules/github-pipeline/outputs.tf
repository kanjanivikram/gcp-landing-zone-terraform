output "project_id" {
  description = "CI/CD project ID."
  value       = google_project.cicd.project_id
}

output "service_accounts" {
  description = "Service account emails for the plan and apply jobs."
  value       = { for name, account in google_service_account.terraform : name => account.email }
}

output "state_bucket" {
  description = "Bucket for the gcs backend."
  value       = google_storage_bucket.state.name
}

output "workload_identity_providers" {
  description = "Provider names for google-github-actions/auth, for the plan and apply jobs."
  value       = { for name, provider in google_iam_workload_identity_pool_provider.github : name => provider.name }
}
