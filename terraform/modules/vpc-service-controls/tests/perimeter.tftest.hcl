mock_provider "google" {}

variables {
  org_id              = "123456789012"
  name_prefix         = "acme-bank"
  project_numbers     = ["111", "222"]
  restricted_services = ["storage.googleapis.com", "aiplatform.googleapis.com"]
  accessible_services = ["sts.googleapis.com"]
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
    condition     = length(google_access_context_manager_service_perimeter.regulated.status) == 1
    error_message = "Enforced mode must fill status."
  }

  # Dropping spec here made the API refuse the change from dry-run to enforced.
  assert {
    condition     = length(google_access_context_manager_service_perimeter.regulated.spec) == 1 && google_access_context_manager_service_perimeter.regulated.use_explicit_dry_run_spec == true
    error_message = "Enforcing must keep the dry-run rules, or the switch from dry-run fails."
  }

  assert {
    condition     = toset(google_access_context_manager_service_perimeter.regulated.status[0].resources) == toset(["projects/111", "projects/222"])
    error_message = "Every project must be inside the perimeter."
  }
}

run "audit_logs_still_arrive_when_enforced" {
  command = plan

  variables {
    dry_run = false
    log_sink = {
      writer_identity = "serviceAccount:o123@gcp-sa-logging.iam.gserviceaccount.com"
      project_number  = "111"
    }
  }

  assert {
    condition = anytrue([
      for rule in google_access_context_manager_service_perimeter.regulated.status[0].ingress_policies :
      contains(rule.ingress_from[0].identities, "serviceAccount:o123@gcp-sa-logging.iam.gserviceaccount.com") &&
      contains(rule.ingress_to[0].resources, "projects/111") &&
      contains(rule.ingress_to[0].operations[*].service_name, "logging.googleapis.com")
    ])
    error_message = "An enforced perimeter blocks the log sink unless an ingress rule lets its writer in. The audit trail would stop."
  }
}

run "nobody_else_gets_in" {
  command = plan

  assert {
    condition     = length(google_access_context_manager_service_perimeter.regulated.spec[0].ingress_policies) == 0
    error_message = "No ingress rule may exist unless it was asked for."
  }
}

run "trusted_identities_get_in" {
  command = plan

  variables {
    trusted_identities = ["group:gcp-platform@example.com"]
  }

  assert {
    condition     = one(google_access_context_manager_service_perimeter.regulated.spec[0].ingress_policies).ingress_from[0].identities == toset(["group:gcp-platform@example.com"]) || tolist(one(google_access_context_manager_service_perimeter.regulated.spec[0].ingress_policies).ingress_from[0].identities) == tolist(["group:gcp-platform@example.com"])
    error_message = "Only the listed identities may pass."
  }

  assert {
    condition     = one(google_access_context_manager_service_perimeter.regulated.spec[0].ingress_policies).ingress_from[0].identity_type == null
    error_message = "Never open the perimeter to a whole class of identities."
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

# GKE nodes need more than the protected services. Without these, enforcing
# the perimeter cuts off Workload Identity, image streaming and autoscaling.
run "gke_plumbing_stays_reachable" {
  command = plan

  variables {
    dry_run = false
  }

  assert {
    condition = alltrue([
      for mode in ["spec", "status"] :
      toset(google_access_context_manager_service_perimeter.regulated[mode][0].vpc_accessible_services[0].allowed_services) == toset(["RESTRICTED-SERVICES", "sts.googleapis.com"])
    ])
    error_message = "Networks inside the perimeter must reach the accessible services in both modes."
  }
}
