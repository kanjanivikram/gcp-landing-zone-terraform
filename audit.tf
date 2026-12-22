# ---------------------------------------------------------------------------
# Data Access audit logs and security contacts
# ---------------------------------------------------------------------------

# Who read or changed which data, across every service. Required evidence for
# most regulated workloads, including AI systems that touch customer data.
resource "google_organization_iam_audit_config" "data_access" {
  count = var.enable_data_access_logs ? 1 : 0

  org_id  = var.org_id
  service = "allServices"

  audit_log_config {
    log_type = "ADMIN_READ"
  }

  audit_log_config {
    log_type = "DATA_READ"
  }

  audit_log_config {
    log_type = "DATA_WRITE"
  }
}

resource "google_essential_contacts_contact" "security" {
  count = var.security_contact_email == null ? 0 : 1

  parent                              = local.org_parent
  email                               = var.security_contact_email
  language_tag                        = "en"
  notification_category_subscriptions = ["SECURITY", "TECHNICAL", "LEGAL", "SUSPENSION"]
}
