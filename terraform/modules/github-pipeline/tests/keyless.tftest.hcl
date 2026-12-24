mock_provider "google" {}
mock_provider "random" {}
mock_provider "time" {}

variables {
  org_id          = "123456789012"
  parent          = "organizations/123456789012"
  folder_id       = "folders/222222222222"
  billing_account = "000000-000000-000000"
  project_prefix  = "acme"
  repository_id   = "555"
  owner_id        = "777"
}

run "only_this_repository_is_trusted" {
  command = plan

  assert {
    condition     = alltrue([for p in google_iam_workload_identity_pool_provider.github : strcontains(p.attribute_condition, "assertion.repository_id == '555'") && strcontains(p.attribute_condition, "assertion.repository_owner_id == '777'")])
    error_message = "GitHub signs tokens for every repository in the world. The condition is what keeps the others out."
  }
}

run "only_main_can_apply" {
  command = plan

  assert {
    condition     = strcontains(google_iam_workload_identity_pool_provider.github["apply"].attribute_condition, "assertion.ref == 'refs/heads/main'") && strcontains(google_iam_workload_identity_pool_provider.github["apply"].attribute_condition, "assertion.environment == 'production'")
    error_message = "Apply must need both the main branch and the protected environment."
  }

  assert {
    condition = setintersection(
      keys(google_iam_workload_identity_pool_provider.github["plan"].attribute_mapping),
      keys(google_iam_workload_identity_pool_provider.github["apply"].attribute_mapping),
    ) == toset(["google.subject"])
    error_message = "Plan and apply tokens must not share an attribute, or a pull request could match the apply binding."
  }
}

run "plan_identity_is_read_only" {
  command = plan

  assert {
    condition = alltrue([
      for role in concat(local.organization_roles.plan, local.parent_roles.plan, local.billing_roles.plan, local.state_roles.plan) :
      can(regex("(?i)(viewer|reader|reviewer|browser)$", role))
    ])
    error_message = "Anyone who can open a pull request uses the plan identity, so it must only read."
  }

  assert {
    condition     = alltrue([for role in concat(local.organization_roles.apply, local.parent_roles.apply) : !contains(["roles/owner", "roles/editor"], role)])
    error_message = "No basic roles, even for apply."
  }
}

# A person runs the first apply and owns the projects it makes. The pipeline
# has to be able to change them afterwards.
run "apply_can_change_projects_it_did_not_create" {
  command = plan

  assert {
    condition     = contains(local.parent_roles.apply, "roles/resourcemanager.projectMover")
    error_message = "Without resourcemanager.projects.update, the first label or name change fails with a 403."
  }
}

run "quota_project_has_every_api" {
  command = plan

  assert {
    condition = length(setsubtract(
      ["billingbudgets.googleapis.com", "compute.googleapis.com", "dns.googleapis.com", "logging.googleapis.com", "monitoring.googleapis.com"],
      keys(google_project_service.cicd),
    )) == 0
    error_message = "The pipeline bills its API calls to this project, so the APIs of every layer must be on here."
  }
}

run "folder_scope_grants_on_the_folder" {
  command = plan

  variables {
    parent = "folders/111111111111"
  }

  assert {
    condition     = length(google_organization_iam_member.parent_roles) == 0 && length(google_folder_iam_member.parent_roles) == length(local.parent_grants)
    error_message = "A folder landing zone must grant its roles on the folder."
  }
}

run "state_is_protected" {
  command = plan

  assert {
    condition     = google_storage_bucket.state.versioning[0].enabled && google_storage_bucket.state.public_access_prevention == "enforced" && google_storage_bucket.state.uniform_bucket_level_access && google_storage_bucket.state.force_destroy == false
    error_message = "State holds the keys to everything: keep it versioned, private and hard to delete."
  }
}

run "names_are_rejected_as_ids" {
  command = plan

  variables {
    repository_id = "kanjanivikram/gcp-landing-zone-terraform"
    owner_id      = "kanjanivikram"
  }

  expect_failures = [var.repository_id, var.owner_id]
}
