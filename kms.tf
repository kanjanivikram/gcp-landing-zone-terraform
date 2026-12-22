# ---------------------------------------------------------------------------
# Customer-managed encryption keys (CMEK)
# ---------------------------------------------------------------------------

resource "google_kms_key_ring" "security" {
  project  = google_project.logging.project_id
  name     = "${var.project_prefix}-security"
  location = var.log_location

  depends_on = [google_project_service.logging]
}

resource "google_kms_crypto_key" "audit_logs" {
  name            = "audit-logs"
  key_ring        = google_kms_key_ring.security.id
  rotation_period = var.kms_rotation_period
  labels          = local.common_labels

  version_template {
    algorithm        = "GOOGLE_SYMMETRIC_ENCRYPTION"
    protection_level = var.kms_protection_level
  }
}
