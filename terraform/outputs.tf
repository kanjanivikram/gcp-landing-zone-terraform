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

output "github_pipeline" {
  description = "Values for the GitHub Actions workflow and the state backend (null when disabled)."
  value = one([
    for pipeline in module.github_pipeline : {
      project_id                  = pipeline.project_id
      service_accounts            = pipeline.service_accounts
      state_bucket                = pipeline.state_bucket
      workload_identity_providers = pipeline.workload_identity_providers
    }
  ])
}

output "logging_project_id" {
  description = "Project ID of the shared logging project."
  value       = module.central_logging.project_id
}

output "security_alerts" {
  description = "Names of the security alert policies (empty when disabled)."
  value       = flatten(module.security_alerts[*].alert_names)
}

output "service_perimeter_name" {
  description = "Resource name of the VPC Service Controls perimeter (empty when disabled)."
  value       = try(module.vpc_service_controls[0].perimeter_name, "")
}

output "shared_network" {
  description = "Shared VPC host project, network and subnets (null when disabled)."
  value = one([
    for network in module.shared_network : {
      host_project_id = network.host_project_id
      network_id      = network.network_id
      subnet_ids      = network.subnet_ids
    }
  ])
}

output "workload_project_ids" {
  description = "Map of workload project name to project ID."
  value       = { for name, project in module.workload_projects : name => project.project_id }
}
