# Lets one GitHub repository deploy this landing zone without any stored key.
# Pull requests can only plan. Only the main branch, running in a protected
# GitHub environment, can apply.

locals {
  on_folder = startswith(var.parent, "folders/")
  parent_id = split("/", var.parent)[1]

  # Numeric IDs, because a deleted repository or owner name can be claimed by
  # someone else.
  from_repository = "assertion.repository_id == '${var.repository_id}' && assertion.repository_owner_id == '${var.owner_id}'"

  identities = {
    plan = {
      description = "Reads the landing zone. Used by pull requests"
      condition   = local.from_repository
    }
    apply = {
      description = "Changes the landing zone. Used by ${var.branch} after approval"
      condition   = "${local.from_repository} && assertion.ref == 'refs/heads/${var.branch}' && assertion.environment == '${var.environment}'"
    }
  }

  # Roles needed at the organization even when the landing zone sits in a
  # folder. Security Reviewer lets Terraform read back the grants made here.
  organization_roles = {
    plan = [
      "roles/accesscontextmanager.policyReader",
      "roles/iam.securityReviewer",
      "roles/orgpolicy.policyViewer",
    ]
    apply = [
      "roles/accesscontextmanager.policyAdmin",
      "roles/iam.securityReviewer",
      "roles/orgpolicy.policyAdmin",
    ]
  }

  billing_roles = {
    plan  = ["roles/billing.viewer"]
    apply = ["roles/billing.costsManager", "roles/billing.user"]
  }

  state_roles = {
    plan  = ["roles/storage.legacyBucketReader", "roles/storage.objectViewer"]
    apply = ["roles/storage.objectAdmin"]
  }

  # Everything else is granted on the landing zone's parent.
  parent_roles = {
    plan = [
      "roles/browser",
      "roles/cloudkms.viewer",
      "roles/compute.viewer",
      "roles/dns.reader",
      "roles/essentialcontacts.viewer",
      "roles/iam.serviceAccountViewer",
      "roles/iam.workloadIdentityPoolViewer",
      "roles/logging.viewer",
      "roles/monitoring.viewer",
      "roles/serviceusage.serviceUsageViewer",
    ]
    apply = [
      "roles/cloudkms.admin",
      "roles/compute.networkAdmin",
      "roles/compute.securityAdmin",
      "roles/compute.xpnAdmin",
      "roles/dns.admin",
      "roles/essentialcontacts.admin",
      "roles/iam.securityAdmin",
      "roles/iam.serviceAccountAdmin",
      "roles/iam.workloadIdentityPoolAdmin",
      "roles/logging.admin",
      "roles/monitoring.admin",
      "roles/resourcemanager.folderAdmin",
      "roles/resourcemanager.projectCreator",
      "roles/resourcemanager.projectDeleter",
      "roles/resourcemanager.projectMover", # the only narrow role that can update a project
      "roles/serviceusage.serviceUsageAdmin",
      "roles/storage.admin",
    ]
  }

  organization_grants = merge([
    for identity, roles in local.organization_roles : { for role in roles : "${identity} ${role}" => { identity = identity, role = role } }
  ]...)

  parent_grants = merge([
    for identity, roles in local.parent_roles : { for role in roles : "${identity} ${role}" => { identity = identity, role = role } }
  ]...)

  billing_grants = merge([
    for identity, roles in local.billing_roles : { for role in roles : "${identity} ${role}" => { identity = identity, role = role } }
  ]...)

  state_grants = merge([
    for identity, roles in local.state_roles : { for role in roles : "${identity} ${role}" => { identity = identity, role = role } }
  ]...)
}

# ---------------------------------------------------------------------------
# Project for deployment identities and Terraform state
# ---------------------------------------------------------------------------

resource "random_id" "suffix" {
  byte_length = 2
}

resource "google_project" "cicd" {
  #checkov:skip=CKV2_GCP_5:Audit logging is set for every project at once, on the organization or folder, in modules/central-logging

  name                = "${var.project_prefix}-cicd"
  project_id          = "${var.project_prefix}-cicd-${random_id.suffix.hex}"
  folder_id           = var.folder_id
  billing_account     = var.billing_account
  auto_create_network = false
  deletion_policy     = var.deletion_protection ? "PREVENT" : "DELETE"
  labels              = var.labels
}

# This is also the pipeline's quota project, so every API that the landing zone
# calls has to be on here, not only the ones this project uses itself.
resource "google_project_service" "cicd" {
  for_each = toset([
    "accesscontextmanager.googleapis.com",
    "billingbudgets.googleapis.com",
    "cloudbilling.googleapis.com",
    "cloudkms.googleapis.com",
    "cloudresourcemanager.googleapis.com",
    "compute.googleapis.com",
    "dns.googleapis.com",
    "essentialcontacts.googleapis.com",
    "iam.googleapis.com",
    "iamcredentials.googleapis.com",
    "logging.googleapis.com",
    "monitoring.googleapis.com",
    "orgpolicy.googleapis.com",
    "serviceusage.googleapis.com",
    "storage.googleapis.com",
    "sts.googleapis.com",
  ])

  project            = google_project.cicd.project_id
  service            = each.key
  disable_on_destroy = false
}

# APIs in a new project can refuse calls for a few minutes after they're on.
resource "time_sleep" "apis" {
  create_duration = "300s"

  depends_on = [google_project_service.cicd]
}

# ---------------------------------------------------------------------------
# Trust between GitHub and Google Cloud
# ---------------------------------------------------------------------------

resource "google_iam_workload_identity_pool" "github" {
  project                   = google_project.cicd.project_id
  workload_identity_pool_id = "github"
  display_name              = "GitHub Actions"

  depends_on = [time_sleep.apis]
}

# One provider per identity. Each maps the repository to its own attribute, so
# a token accepted by the plan provider can never match the apply binding.
resource "google_iam_workload_identity_pool_provider" "github" {
  #checkov:skip=CKV_GCP_125:The check only accepts assertion.sub, which holds reusable names. The condition uses the numeric repository and owner IDs

  for_each = local.identities

  project                            = google_project.cicd.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github-${each.key}"
  display_name                       = "GitHub Actions ${each.key}"
  description                        = each.value.description
  attribute_condition                = each.value.condition

  attribute_mapping = {
    "google.subject"                   = "assertion.sub"
    "attribute.${each.key}_repository" = "assertion.repository_id"
  }

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account" "terraform" {
  for_each = local.identities

  project      = google_project.cicd.project_id
  account_id   = "terraform-${each.key}"
  display_name = "Terraform ${each.key}"
  description  = each.value.description

  depends_on = [time_sleep.apis]
}

resource "google_service_account_iam_member" "github" {
  for_each = local.identities

  service_account_id = google_service_account.terraform[each.key].name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/attribute.${each.key}_repository/${var.repository_id}"
}

# ---------------------------------------------------------------------------
# What each identity may do
# ---------------------------------------------------------------------------

resource "google_organization_iam_member" "organization_roles" {
  for_each = local.organization_grants

  org_id = var.org_id
  role   = each.value.role
  member = google_service_account.terraform[each.value.identity].member
}

resource "google_organization_iam_member" "parent_roles" {
  for_each = local.on_folder ? {} : local.parent_grants

  org_id = local.parent_id
  role   = each.value.role
  member = google_service_account.terraform[each.value.identity].member
}

resource "google_folder_iam_member" "parent_roles" {
  for_each = local.on_folder ? local.parent_grants : {}

  folder = var.parent
  role   = each.value.role
  member = google_service_account.terraform[each.value.identity].member
}

resource "google_billing_account_iam_member" "billing_roles" {
  for_each = local.billing_grants

  billing_account_id = var.billing_account
  role               = each.value.role
  member             = google_service_account.terraform[each.value.identity].member
}

resource "google_project_iam_member" "quota" {
  for_each = local.identities

  project = google_project.cicd.project_id
  role    = "roles/serviceusage.serviceUsageConsumer"
  member  = google_service_account.terraform[each.key].member
}

# ---------------------------------------------------------------------------
# Terraform state: versioned, private and encrypted with its own key
# ---------------------------------------------------------------------------

resource "google_kms_key_ring" "state" {
  project  = google_project.cicd.project_id
  name     = "terraform-state"
  location = var.location

  depends_on = [time_sleep.apis]
}

resource "google_kms_crypto_key" "state" {
  #checkov:skip=CKV_GCP_82:prevent_destroy can't be a variable and would block sandbox teardown. Google keeps destroyed keys for 30 days, the project is protected from deletion, and an alert fires

  name            = "terraform-state"
  key_ring        = google_kms_key_ring.state.id
  rotation_period = var.kms_rotation_period
  labels          = var.labels

  version_template {
    algorithm        = "GOOGLE_SYMMETRIC_ENCRYPTION"
    protection_level = var.kms_protection_level
  }
}

data "google_storage_project_service_account" "cicd" {
  project = google_project.cicd.project_id

  depends_on = [time_sleep.apis]
}

# Reading the address above creates the service account. Let it settle.
resource "time_sleep" "storage_service_account" {
  create_duration = "60s"

  triggers = {
    member = data.google_storage_project_service_account.cicd.member
  }
}

resource "google_kms_crypto_key_iam_member" "state" {
  crypto_key_id = google_kms_crypto_key.state.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = time_sleep.storage_service_account.triggers["member"]
}

resource "google_storage_bucket" "state" {
  #checkov:skip=CKV_GCP_62:Data Access audit logs already record every read and write, in the central bucket

  project                     = google_project.cicd.project_id
  name                        = "${google_project.cicd.project_id}-tfstate"
  location                    = var.location
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = !var.deletion_protection
  labels                      = var.labels

  versioning {
    enabled = true
  }

  encryption {
    default_kms_key_name = google_kms_crypto_key.state.id
  }

  soft_delete_policy {
    retention_duration_seconds = 2592000
  }

  lifecycle_rule {
    action {
      type = "Delete"
    }

    condition {
      num_newer_versions = 50
      with_state         = "ARCHIVED"
    }
  }

  depends_on = [google_kms_crypto_key_iam_member.state]
}

resource "google_storage_bucket_iam_member" "state" {
  for_each = local.state_grants

  bucket = google_storage_bucket.state.name
  role   = each.value.role
  member = google_service_account.terraform[each.value.identity].member
}
