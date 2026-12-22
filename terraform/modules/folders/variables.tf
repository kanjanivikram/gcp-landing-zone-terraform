variable "admin_group" {
  description = "Google group granted Folder Admin on every folder. Null skips the grant."
  type        = string
  default     = null
}

variable "deletion_protection" {
  description = "Block terraform destroy on the folders."
  type        = bool
  default     = true
}

variable "names" {
  description = "Folder names."
  type        = set(string)
}

variable "parent" {
  description = "Where to create the folders: organizations/NNN or folders/NNN."
  type        = string
}
