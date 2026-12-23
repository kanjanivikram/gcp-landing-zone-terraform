output "audit_log_bucket_id" {
  description = "Central audit log bucket."
  value       = module.landing_zone.audit_log_bucket_id
}

output "enforced_org_policies" {
  description = "Organization policy constraints that are now set."
  value       = module.landing_zone.enforced_org_policies
}

output "folder_ids" {
  description = "Environment folders created by the landing zone."
  value       = module.landing_zone.folder_ids
}

output "github_pipeline" {
  description = "Values for the GitHub Actions workflow and the state backend."
  value       = module.landing_zone.github_pipeline
}

output "logging_project_id" {
  description = "Shared logging project."
  value       = module.landing_zone.logging_project_id
}

output "security_alerts" {
  description = "Names of the security alerts."
  value       = module.landing_zone.security_alerts
}

output "service_perimeter_name" {
  description = "VPC Service Controls perimeter."
  value       = module.landing_zone.service_perimeter_name
}

output "shared_network" {
  description = "Shared VPC host project, network and subnets."
  value       = module.landing_zone.shared_network
}

output "workload_project_ids" {
  description = "Project IDs of the workload projects."
  value       = module.landing_zone.workload_project_ids
}
