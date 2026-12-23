mock_provider "google" {}

variables {
  org_id              = "123456789012"
  name_prefix         = "acme-bank"
  project_numbers     = ["111", "222"]
  restricted_services = ["storage.googleapis.com", "aiplatform.googleapis.com"]
  access_policy_id    = "987654321"
}

run "dry_run_only_logs" {
  command = plan

  assert {
    condition     = google_access_context_manager_service_perimeter.regulated.use_explicit_dry_run_spec == true && length(google_access_context_manager_service_perimeter.regulated.spec) == 1 && length(google_access_context_manager_service_perimeter.regulated.status) == 0
    error_message = "Dry-run must fill spec and leave status empty, or the perimeter starts blocking."
  }

  assert {
    condition     = google_access_context_manager_service_perimeter.regulated.name == "accessPolicies/987654321/servicePerimeters/acme_bank_regulated"
    error_message = "Hyphens aren't allowed in perimeter names."
  }
}

run "enforced_mode_blocks" {
  command = plan

  variables {
    dry_run = false
  }

  assert {
    condition     = length(google_access_context_manager_service_perimeter.regulated.status) == 1 && length(google_access_context_manager_service_perimeter.regulated.spec) == 0
    error_message = "Enforced mode must fill status."
  }

  assert {
    condition     = toset(google_access_context_manager_service_perimeter.regulated.status[0].resources) == toset(["projects/111", "projects/222"])
    error_message = "Every project must be inside the perimeter."
  }
}

run "new_policy_is_scoped_to_the_folder" {
  command = plan

  variables {
    access_policy_id = null
    scope_folder     = "folders/111111111111"
  }

  assert {
    condition     = google_access_context_manager_access_policy.main[0].scopes == tolist(["folders/111111111111"])
    error_message = "A test deployment must not create an organization-wide access policy."
  }
}
