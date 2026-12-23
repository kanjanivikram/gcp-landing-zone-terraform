output "host_project_id" {
  description = "Shared VPC host project ID. Available once Shared VPC is on."
  value       = google_compute_shared_vpc_host_project.main.project
}

output "host_project_number" {
  description = "Shared VPC host project number."
  value       = google_project.network.number
}

output "network_id" {
  description = "ID of the Shared VPC network."
  value       = google_compute_network.main.id
}

output "subnet_ids" {
  description = "Map of subnet name to subnet ID."
  value       = { for name, subnet in google_compute_subnetwork.main : name => subnet.id }
}
