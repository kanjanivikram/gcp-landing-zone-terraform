# Wires the modules into one landing zone, either for the whole organization
# or for everything under one folder.

locals {
  parent = var.parent_folder_id == null ? "organizations/${var.org_id}" : "folders/${var.parent_folder_id}"

  labels = {
    managed_by = "terraform"
    component  = "landing-zone"
    data_class = "restricted"
  }
}

module "org_policies" {
  source = "./modules/org-policies"

  parent                 = local.parent
  boolean_constraints    = var.boolean_org_policies
  allowed_locations      = var.allowed_locations
  allowed_customer_ids   = var.allowed_customer_ids
  cmek_required_services = var.cmek_required_services
}

module "folders" {
  source = "./modules/folders"

  parent              = local.parent
  names               = var.environment_folders
  admin_group         = var.folder_admin_group
  deletion_protection = var.deletion_protection

  # Guardrails first. compute.skipDefaultNetworkCreation has to be in force
  # before the logging project exists, or its default network gets in the way.
  depends_on = [module.org_policies]
}

module "central_logging" {
  source = "./modules/central-logging"

  parent                  = local.parent
  folder_id               = module.folders.ids["common"]
  billing_account         = var.billing_account
  project_prefix          = var.project_prefix
  location                = var.log_location
  retention_days          = var.audit_log_retention_days
  lock_bucket             = var.lock_audit_log_bucket
  enable_data_access_logs = var.enable_data_access_logs
  kms_protection_level    = var.kms_protection_level
  kms_rotation_period     = var.kms_rotation_period
  deletion_protection     = var.deletion_protection
  labels                  = local.labels
}

module "vpc_service_controls" {
  source = "./modules/vpc-service-controls"
  count  = var.enable_vpc_service_controls ? 1 : 0

  org_id              = var.org_id
  scope_folder        = var.parent_folder_id == null ? null : local.parent
  access_policy_id    = var.access_policy_id
  name_prefix         = var.project_prefix
  dry_run             = var.vpc_sc_dry_run
  restricted_services = var.vpc_sc_restricted_services
  project_numbers     = concat([module.central_logging.project_number], var.vpc_sc_project_numbers)
}

resource "google_essential_contacts_contact" "security" {
  count = var.security_contact_email == null ? 0 : 1

  parent                              = local.parent
  email                               = var.security_contact_email
  language_tag                        = "en"
  notification_category_subscriptions = ["SECURITY", "TECHNICAL", "LEGAL", "SUSPENSION"]
}
