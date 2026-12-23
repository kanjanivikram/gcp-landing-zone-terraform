# One logging project with a CMEK-encrypted bucket that collects audit logs
# from every project under the parent, including projects created later.

locals {
  on_folder = startswith(var.parent, "folders/")
  parent_id = split("/", var.parent)[1]

  log_types = concat(
    ["activity", "system_event", "policy", "access_transparency"],
    var.enable_data_access_logs ? ["data_access"] : [],
  )

  log_filter = join(" OR ", [
    for t in local.log_types : "logName:\"logs/cloudaudit.googleapis.com%2F${t}\""
  ])

  data_access_types = var.enable_data_access_logs ? ["ADMIN_READ", "DATA_READ", "DATA_WRITE"] : []

  writer_identity = local.on_folder ? google_logging_folder_sink.audit[0].writer_identity : google_logging_organization_sink.audit[0].writer_identity
}

# ---------------------------------------------------------------------------
# Project and key
# ---------------------------------------------------------------------------

# Project IDs and key ring names can't be reused right away after a destroy,
# so each deployment gets its own suffix.
resource "random_id" "suffix" {
  byte_length = 2
}

resource "google_project" "logging" {
  #checkov:skip=CKV2_GCP_5:Audit logging is set for every project at once, on the organization or folder, in modules/central-logging

  name                = "${var.project_prefix}-logging"
  project_id          = "${var.project_prefix}-logging-${random_id.suffix.hex}"
  folder_id           = var.folder_id
  billing_account     = var.billing_account
  auto_create_network = false
  deletion_policy     = var.deletion_protection ? "PREVENT" : "DELETE"
  labels              = var.labels
}

resource "google_project_service" "logging" {
  for_each = toset(["logging.googleapis.com", "cloudkms.googleapis.com"])

  project            = google_project.logging.project_id
  service            = each.key
  disable_on_destroy = false
}

# In a new project, Cloud KMS can keep refusing some calls for a few minutes
# after it is turned on. A failure here leaves a half-created key behind, so
# wait it out.
resource "time_sleep" "apis" {
  create_duration = "300s"

  depends_on = [google_project_service.logging]
}

resource "google_kms_key_ring" "logging" {
  project  = google_project.logging.project_id
  name     = "${var.project_prefix}-security"
  location = var.location

  depends_on = [time_sleep.apis]
}

resource "google_kms_crypto_key" "audit_logs" {
  #checkov:skip=CKV_GCP_82:prevent_destroy can't be a variable and would block sandbox teardown. Google keeps destroyed keys for 30 days, the project is protected from deletion, and an alert fires

  name            = "audit-logs"
  key_ring        = google_kms_key_ring.logging.id
  rotation_period = var.kms_rotation_period
  labels          = var.labels

  version_template {
    algorithm        = "GOOGLE_SYMMETRIC_ENCRYPTION"
    protection_level = var.kms_protection_level
  }
}

data "google_logging_project_cmek_settings" "logging" {
  project = google_project.logging.project_id

  depends_on = [time_sleep.apis]
}

# Reading the settings above makes Google Cloud create the logging service
# account. Give it a moment before granting it access to the key.
resource "time_sleep" "log_service_account" {
  create_duration = "60s"

  triggers = {
    email = data.google_logging_project_cmek_settings.logging.service_account_id
  }
}

resource "google_kms_crypto_key_iam_member" "log_router" {
  crypto_key_id = google_kms_crypto_key.audit_logs.id
  role          = "roles/cloudkms.cryptoKeyEncrypterDecrypter"
  member        = "serviceAccount:${time_sleep.log_service_account.triggers["email"]}"
}

# ---------------------------------------------------------------------------
# Bucket
# ---------------------------------------------------------------------------

resource "google_logging_project_bucket_config" "audit" {
  project          = google_project.logging.project_id
  location         = var.location
  bucket_id        = "org-audit-logs"
  retention_days   = var.retention_days
  locked           = var.lock_bucket
  enable_analytics = true
  description      = "Central Cloud Audit Logs. CMEK-encrypted; optionally locked so retention cannot be shortened."

  cmek_settings {
    kms_key_name = google_kms_crypto_key.audit_logs.id
  }

  depends_on = [google_kms_crypto_key_iam_member.log_router]
}

# ---------------------------------------------------------------------------
# Sink: organization or folder, depending on the parent
# ---------------------------------------------------------------------------

resource "google_logging_organization_sink" "audit" {
  count = local.on_folder ? 0 : 1

  name             = "org-audit-logs"
  org_id           = local.parent_id
  destination      = "logging.googleapis.com/${google_logging_project_bucket_config.audit.id}"
  filter           = local.log_filter
  include_children = true
}

resource "google_logging_folder_sink" "audit" {
  count = local.on_folder ? 1 : 0

  name             = "org-audit-logs"
  folder           = local.parent_id
  destination      = "logging.googleapis.com/${google_logging_project_bucket_config.audit.id}"
  filter           = local.log_filter
  include_children = true
}

resource "google_project_iam_member" "sink_writer" {
  project = google_project.logging.project_id
  role    = "roles/logging.bucketWriter"
  member  = local.writer_identity
}

# ---------------------------------------------------------------------------
# Data Access audit logs: who read or changed which data, in every service
# ---------------------------------------------------------------------------

resource "google_organization_iam_audit_config" "data_access" {
  count = !local.on_folder && var.enable_data_access_logs ? 1 : 0

  org_id  = local.parent_id
  service = "allServices"

  dynamic "audit_log_config" {
    for_each = local.data_access_types
    content {
      log_type = audit_log_config.value
    }
  }
}

resource "google_folder_iam_audit_config" "data_access" {
  count = local.on_folder && var.enable_data_access_logs ? 1 : 0

  folder  = var.parent
  service = "allServices"

  dynamic "audit_log_config" {
    for_each = local.data_access_types
    content {
      log_type = audit_log_config.value
    }
  }
}
