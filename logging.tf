# ---------------------------------------------------------------------------
# Shared logging project and central, CMEK-encrypted audit log bucket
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
  for_each = toset(["logging.googleapis.com", "cloudkms.googleapis.com"])

  project            = google_project.logging.project_id
  service            = each.key
  disable_on_destroy = false
}

data "google_logging_project_cmek_settings" "logging" {
  project = google_project.logging.project_id

  depends_on = [google_project_service.logging]
}

resource "google_kms_crypto_key_iam_member" "log_router" {
  crypto_key_id = google_kms_crypto_key.audit_logs.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = "serviceAccount:${data.google_logging_project_cmek_settings.logging.service_account_id}"
}

resource "google_logging_project_bucket_config" "audit" {
  project          = google_project.logging.project_id
  location         = var.log_location
  bucket_id        = "org-audit-logs"
  retention_days   = var.audit_log_retention_days
  locked           = var.lock_audit_log_bucket
  enable_analytics = true
  description      = "Organization-wide Cloud Audit Logs. CMEK-encrypted; optionally locked so retention cannot be shortened."

  cmek_settings {
    kms_key_name = google_kms_crypto_key.audit_logs.id
  }

  depends_on = [google_kms_crypto_key_iam_member.log_router]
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
