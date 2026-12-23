output "access_policy_id" {
  description = "Access policy that holds the perimeter."
  value       = local.access_policy_id
}

output "perimeter_name" {
  description = "Resource name of the perimeter."
  value       = google_access_context_manager_service_perimeter.regulated.name
}

output "project_numbers" {
  description = "Projects inside the perimeter."
  value       = var.project_numbers
}
