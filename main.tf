# ---------------------------------------------------------------------------
# Resource hierarchy
# ---------------------------------------------------------------------------

resource "google_folder" "environment" {
  for_each = var.environment_folders

  display_name = each.key
  parent       = local.org_parent
}

resource "google_folder_iam_member" "folder_admin" {
  for_each = var.folder_admin_group == null ? toset([]) : var.environment_folders

  folder = google_folder.environment[each.key].name
  role   = "roles/resourcemanager.folderAdmin"
  member = "group:${var.folder_admin_group}"
}

# ---------------------------------------------------------------------------
# Shared logging project and central audit log bucket
# ---------------------------------------------------------------------------

resource "random_id" "logging_suffix" {
  byte_length = 2
}

resource "google_project" "logging" {
  name                = "${var.project_prefix}-logging"
  project_id          = "${var.project_prefix}-logging-${random_id.logging_suffix.hex}"
  folder_id           = google_folder.environment["common"].name
  billing_account     = var.billing_account
  auto_create_network = false
  labels              = local.common_labels
}

resource "google_project_service" "logging" {
  project            = google_project.logging.project_id
  service            = "logging.googleapis.com"
  disable_on_destroy = false
}

resource "google_logging_project_bucket_config" "audit" {
  project        = google_project.logging.project_id
  location       = var.log_location
  bucket_id      = "org-audit-logs"
  retention_days = var.audit_log_retention_days
  description    = "Organization-wide Cloud Audit Logs (Admin Activity, System Event, Policy Denied, Access Transparency)."

  depends_on = [google_project_service.logging]
}

resource "google_logging_organization_sink" "audit" {
  name             = "org-audit-logs"
  org_id           = var.org_id
  destination      = "logging.googleapis.com/${google_logging_project_bucket_config.audit.id}"
  filter           = local.audit_log_filter
  include_children = true
}

resource "google_project_iam_member" "audit_sink_writer" {
  project = google_project.logging.project_id
  role    = "roles/logging.bucketWriter"
  member  = google_logging_organization_sink.audit.writer_identity
}

# ---------------------------------------------------------------------------
# Organization policy guardrails
# ---------------------------------------------------------------------------

resource "google_org_policy_policy" "boolean" {
  for_each = var.boolean_org_policies

  name   = "${local.org_parent}/policies/${each.key}"
  parent = local.org_parent

  spec {
    rules {
      enforce = "TRUE"
    }
  }
}

resource "google_org_policy_policy" "resource_locations" {
  count = length(var.allowed_locations) > 0 ? 1 : 0

  name   = "${local.org_parent}/policies/gcp.resourceLocations"
  parent = local.org_parent

  spec {
    rules {
      values {
        allowed_values = var.allowed_locations
      }
    }
  }
}
