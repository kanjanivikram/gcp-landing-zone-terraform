# Whole landing zone with mocked providers: no Google Cloud account, no cost.

mock_provider "google" {
  mock_resource "google_folder" {
    defaults = { name = "folders/222222222222" }
  }

  mock_resource "google_project" {
    defaults = { number = "444444444444" }
  }

  mock_resource "google_kms_key_ring" {
    defaults = { id = "projects/acme/locations/us/keyRings/ring" }
  }

  mock_resource "google_kms_crypto_key" {
    defaults = { id = "projects/acme/locations/us/keyRings/ring/cryptoKeys/key" }
  }

  mock_resource "google_logging_project_bucket_config" {
    defaults = { id = "projects/acme/locations/us/buckets/org-audit-logs" }
  }

  mock_resource "google_access_context_manager_access_policy" {
    defaults = { name = "987654321" }
  }

  mock_resource "google_compute_network" {
    defaults = { id = "projects/acme/global/networks/shared-vpc" }
  }

  mock_resource "google_iam_workload_identity_pool" {
    defaults = { name = "projects/444444444444/locations/global/workloadIdentityPools/github" }
  }

  mock_resource "google_service_account" {
    defaults = {
      name   = "projects/acme/serviceAccounts/terraform@acme.iam.gserviceaccount.com"
      email  = "terraform@acme.iam.gserviceaccount.com"
      member = "serviceAccount:terraform@acme.iam.gserviceaccount.com"
    }
  }

  mock_resource "google_iam_workload_identity_pool_provider" {
    defaults = { name = "projects/444444444444/locations/global/workloadIdentityPools/github/providers/github" }
  }

  mock_resource "google_logging_organization_sink" {
    defaults = { writer_identity = "serviceAccount:o123@gcp-sa-logging.iam.gserviceaccount.com" }
  }

  mock_resource "google_logging_folder_sink" {
    defaults = { writer_identity = "serviceAccount:f111@gcp-sa-logging.iam.gserviceaccount.com" }
  }

  mock_data "google_logging_project_cmek_settings" {
    defaults = { service_account_id = "cmek-p444@gcp-sa-logging.iam.gserviceaccount.com" }
  }

  mock_data "google_storage_project_service_account" {
    defaults = { member = "serviceAccount:service-444@gs-project-accounts.iam.gserviceaccount.com" }
  }
}

mock_provider "random" {}
mock_provider "time" {}

variables {
  org_id          = "123456789012"
  billing_account = "000000-000000-000000"
  project_prefix  = "acme"
}

run "defaults_deploy_only_the_core" {
  command = apply

  assert {
    condition     = length(module.shared_network) == 0 && length(module.security_alerts) == 0 && length(module.github_pipeline) == 0 && length(module.workload_projects) == 0
    error_message = "Optional layers must stay off until someone asks for them."
  }

  assert {
    condition     = length(output.enforced_org_policies) == 20
    error_message = "The README promises 20 guardrails."
  }

  assert {
    condition     = contains(output.enforced_org_policies, "iam.disableServiceAccountKeyCreation") && contains(output.enforced_org_policies, "storage.publicAccessPrevention")
    error_message = "These two guardrails stop the most common breaches."
  }

  assert {
    condition     = output.github_pipeline == null && output.shared_network == null && length(output.security_alerts) == 0
    error_message = "Outputs of disabled layers must be empty."
  }
}

run "everything_on" {
  command = apply

  variables {
    parent_folder_id      = "111111111111"
    enable_shared_network = true
    shared_network_subnets = {
      workloads-us-central1 = { region = "us-central1", cidr = "10.0.0.0/20" }
    }
    security_alert_email = "security@example.com"
    github_pipeline      = { repository_id = "555", owner_id = "777" }
    workload_projects = {
      acme-payments-prod = {
        environment    = "production"
        apis           = ["container.googleapis.com"]
        monthly_budget = 500
      }
    }
  }

  assert {
    condition     = length(output.security_alerts) == 13
    error_message = "All 13 alerts must exist."
  }

  assert {
    condition     = toset(keys(output.workload_project_ids)) == toset(["acme-payments-prod"])
    error_message = "The workload project must be created."
  }

  assert {
    condition     = toset(keys(output.github_pipeline.workload_identity_providers)) == toset(["plan", "apply"])
    error_message = "Plan and apply need separate identities."
  }

  assert {
    condition     = length(module.vpc_service_controls[0].project_numbers) == 3
    error_message = "The logging, network and workload projects belong inside the perimeter. The pipeline project stays outside."
  }

  assert {
    condition     = contains(local.trusted_identities, "serviceAccount:terraform@acme.iam.gserviceaccount.com")
    error_message = "The pipeline must be let through the perimeter, or it locks itself out once it's enforced."
  }
}

run "enforcing_without_a_way_in_warns" {
  command = plan

  variables {
    vpc_sc_dry_run = false
  }

  expect_failures = [check.terraform_can_reach_the_perimeter]
}

run "enforcing_with_a_way_in_is_fine" {
  command = plan

  variables {
    vpc_sc_dry_run            = false
    vpc_sc_trusted_identities = ["group:gcp-platform@example.com"]
  }
}

run "demo_prefix_is_rejected" {
  command = plan

  variables {
    project_prefix = "demo"
  }

  expect_failures = [var.project_prefix]
}

run "common_folder_is_required" {
  command = plan

  variables {
    environment_folders = ["production"]
  }

  expect_failures = [var.environment_folders]
}

run "unknown_environment_is_rejected" {
  command = plan

  variables {
    workload_projects = { acme-app = { environment = "staging" } }
  }

  expect_failures = [var.workload_projects]
}

run "organization_name_is_rejected" {
  command = plan

  variables {
    org_id = "example.com"
  }

  expect_failures = [var.org_id]
}
