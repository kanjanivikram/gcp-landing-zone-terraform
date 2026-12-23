mock_provider "google" {}

variables {
  parent              = "folders/111111111111"
  boolean_constraints = ["iam.disableServiceAccountKeyCreation", "storage.publicAccessPrevention"]
  allowed_locations   = ["in:us-locations"]
}

run "policies_are_enforced_on_the_parent" {
  command = plan

  assert {
    condition     = alltrue([for p in google_org_policy_policy.boolean : p.parent == "folders/111111111111" && startswith(p.name, "folders/111111111111/policies/")])
    error_message = "Every policy must sit on the parent it was given, never on the organization by accident."
  }

  assert {
    condition     = alltrue([for p in google_org_policy_policy.boolean : p.spec[0].rules[0].enforce == "TRUE"])
    error_message = "Every boolean guardrail must be enforced."
  }

  assert {
    condition     = google_org_policy_policy.vm_external_ip.spec[0].rules[0].deny_all == "TRUE"
    error_message = "VMs must never get an external IP address."
  }
}

run "optional_policies_stay_off" {
  command = plan

  variables {
    allowed_locations = []
  }

  assert {
    condition     = length(google_org_policy_policy.resource_locations) == 0 && length(google_org_policy_policy.allowed_member_domains) == 0 && length(google_org_policy_policy.require_cmek) == 0
    error_message = "An empty list must skip the policy. An empty allow list would block everything."
  }
}

run "cmek_policy_denies_unencrypted_services" {
  command = plan

  variables {
    cmek_required_services = ["storage.googleapis.com"]
  }

  assert {
    condition     = tolist(google_org_policy_policy.require_cmek[0].spec[0].rules[0].values[0].denied_values) == tolist(["storage.googleapis.com"])
    error_message = "restrictNonCmekServices works as a deny list."
  }
}
