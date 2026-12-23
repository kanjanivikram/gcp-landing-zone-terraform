# A landing zone inside one test folder. Nothing outside that folder changes.
# For a real rollout, copy this folder (for example environments/organization),
# drop parent_folder_id and turn deletion_protection back on.

provider "google" {
  # Org policy, folder and contact APIs need a quota project with user credentials.
  billing_project       = var.quota_project
  user_project_override = true
}

module "landing_zone" {
  source = "../.."

  org_id           = var.org_id
  parent_folder_id = var.parent_folder_id
  billing_account  = var.billing_account
  project_prefix   = var.project_prefix

  allowed_locations      = ["in:us-locations"]
  allowed_customer_ids   = var.allowed_customer_ids
  folder_admin_group     = var.folder_admin_group
  security_contact_email = var.security_contact_email
  vpc_sc_project_numbers = var.vpc_sc_project_numbers

  # Review the dry-run logs before you enforce the perimeter, and only lock the
  # audit bucket in production: locking cannot be undone.
  kms_protection_level  = var.kms_protection_level
  vpc_sc_dry_run        = true
  lock_audit_log_bucket = false

  vpc_sc_trusted_identities = var.vpc_sc_trusted_identities

  # Optional layers. Each one stays off until you set it in terraform.tfvars.
  enable_shared_network  = var.enable_shared_network
  shared_network_subnets = var.shared_network_subnets
  security_alert_email   = var.security_alert_email
  github_pipeline        = var.github_pipeline
  workload_projects      = var.workload_projects

  # Sandbox only: lets "terraform destroy" remove the folders and project.
  deletion_protection = false
}
