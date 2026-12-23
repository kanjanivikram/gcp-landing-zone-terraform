mock_provider "google" {}
mock_provider "random" {}
mock_provider "time" {}

variables {
  parent          = "organizations/123456789012"
  folder_id       = "folders/222222222222"
  billing_account = "000000-000000-000000"
  project_prefix  = "acme"
}

run "organization_sink_collects_everything" {
  command = plan

  assert {
    condition     = length(google_logging_organization_sink.audit) == 1 && length(google_logging_folder_sink.audit) == 0
    error_message = "An organization parent needs the organization sink."
  }

  assert {
    condition     = google_logging_organization_sink.audit[0].include_children
    error_message = "Without include_children the sink misses every project."
  }

  assert {
    condition     = alltrue([for t in ["activity", "system_event", "policy", "access_transparency", "data_access"] : strcontains(google_logging_organization_sink.audit[0].filter, "%2F${t}\"")])
    error_message = "The sink must route all five audit log types."
  }

  assert {
    condition     = toset(google_organization_iam_audit_config.data_access[0].audit_log_config[*].log_type) == toset(["ADMIN_READ", "DATA_READ", "DATA_WRITE"])
    error_message = "Data Access logs must cover reads and writes."
  }
}

run "folder_scope_never_touches_the_organization" {
  command = plan

  variables {
    parent = "folders/111111111111"
  }

  assert {
    condition     = length(google_logging_organization_sink.audit) == 0 && length(google_organization_iam_audit_config.data_access) == 0
    error_message = "A folder deployment must not create organization resources."
  }

  assert {
    condition     = google_logging_folder_sink.audit[0].folder == "111111111111" && google_folder_iam_audit_config.data_access[0].folder == "folders/111111111111"
    error_message = "The sink and audit config must sit on the test folder."
  }
}

run "bucket_is_encrypted_and_kept_long_enough" {
  command = plan

  assert {
    condition     = google_logging_project_bucket_config.audit.retention_days >= 365
    error_message = "Regulators expect at least a year of audit logs."
  }

  assert {
    condition     = google_kms_crypto_key.audit_logs.version_template[0].protection_level == "HSM" && google_kms_crypto_key.audit_logs.rotation_period == "7776000s"
    error_message = "The audit key must be HSM-backed and rotate every 90 days."
  }

  assert {
    condition     = google_logging_project_bucket_config.audit.locked == false
    error_message = "Locking can't be undone, so it must never be the default."
  }

  assert {
    condition     = google_project.logging.deletion_policy == "PREVENT"
    error_message = "The logging project must be protected from destroy by default."
  }
}
