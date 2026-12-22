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

output "logging_project_id" {
  description = "Shared logging project."
  value       = module.landing_zone.logging_project_id
}

output "service_perimeter_name" {
  description = "VPC Service Controls perimeter."
  value       = module.landing_zone.service_perimeter_name
}
