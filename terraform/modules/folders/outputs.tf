output "ids" {
  description = "Map of folder name to resource name (folders/NNN)."
  value       = { for name, folder in google_folder.environment : name => folder.name }
}
