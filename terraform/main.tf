# Wires the modules into one landing zone, either for the whole organization
# or for everything under one folder.

locals {
  parent = var.parent_folder_id == null ? "organizations/${var.org_id}" : "folders/${var.parent_folder_id}"

  labels = {
    managed_by = "terraform"
    component  = "landing-zone"
    data_class = "restricted"
  }

  # The pipeline runs outside the perimeter, so it needs a way in too.
  trusted_identities = concat(
    var.vpc_sc_trusted_identities,
    flatten([for pipeline in module.github_pipeline : [for email in values(pipeline.service_accounts) : "serviceAccount:${email}"]]),
  )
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
  accessible_services = var.vpc_sc_accessible_services
  trusted_identities  = local.trusted_identities

  log_sink = {
    writer_identity = module.central_logging.sink_writer_identity
    project_number  = module.central_logging.project_number
  }

  project_numbers = concat(
    [module.central_logging.project_number],
    [for network in module.shared_network : network.host_project_number],
    [for name, project in module.workload_projects : project.project_number if var.workload_projects[name].inside_perimeter],
    var.vpc_sc_project_numbers,
  )

  # Turning on Log Analytics fails inside an enforced perimeter, so the log
  # bucket has to be finished first.
  depends_on = [module.central_logging]
}

check "terraform_can_reach_the_perimeter" {
  assert {
    condition     = !var.enable_vpc_service_controls || var.vpc_sc_dry_run || length(local.trusted_identities) > 0
    error_message = "The perimeter is enforced and nobody outside it is trusted, so the next terraform plan will be blocked. Add whoever runs Terraform to vpc_sc_trusted_identities."
  }
}

resource "google_essential_contacts_contact" "security" {
  count = var.security_contact_email == null ? 0 : 1

  parent                              = local.parent
  email                               = var.security_contact_email
  language_tag                        = "en"
  notification_category_subscriptions = ["SECURITY", "TECHNICAL", "LEGAL", "SUSPENSION"]
}

# ---------------------------------------------------------------------------
# Optional layers. Each one stays off until you set its variable.
# ---------------------------------------------------------------------------

module "shared_network" {
  source = "./modules/shared-network"
  count  = var.enable_shared_network ? 1 : 0

  folder_id           = module.folders.ids["common"]
  billing_account     = var.billing_account
  project_prefix      = var.project_prefix
  subnets             = var.shared_network_subnets
  deletion_protection = var.deletion_protection
  labels              = local.labels
}

module "security_alerts" {
  source = "./modules/security-alerts"
  count  = var.security_alert_email == null ? 0 : 1

  project_id = module.central_logging.project_id
  bucket_id  = module.central_logging.bucket_id
  email      = var.security_alert_email
  labels     = local.labels
}

module "github_pipeline" {
  source = "./modules/github-pipeline"
  count  = var.github_pipeline == null ? 0 : 1

  org_id               = var.org_id
  parent               = local.parent
  folder_id            = module.folders.ids["common"]
  billing_account      = var.billing_account
  project_prefix       = var.project_prefix
  repository_id        = var.github_pipeline.repository_id
  owner_id             = var.github_pipeline.owner_id
  branch               = var.github_pipeline.branch
  environment          = var.github_pipeline.environment
  location             = var.log_location
  kms_protection_level = var.kms_protection_level
  kms_rotation_period  = var.kms_rotation_period
  deletion_protection  = var.deletion_protection
  labels               = local.labels
}

module "workload_projects" {
  source   = "./modules/workload-project"
  for_each = var.workload_projects

  name                       = each.key
  folder_id                  = module.folders.ids[each.value.environment]
  billing_account            = var.billing_account
  apis                       = each.value.apis
  monthly_budget             = each.value.monthly_budget
  attach_shared_vpc          = var.enable_shared_network && each.value.shared_network
  shared_vpc_host_project_id = one(module.shared_network[*].host_project_id)
  deletion_protection        = var.deletion_protection
  labels                     = merge(local.labels, { environment = each.value.environment }, each.value.labels)
}
