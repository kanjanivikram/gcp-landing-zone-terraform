mock_provider "google" {}
mock_provider "random" {}
mock_provider "time" {}

variables {
  name            = "acme-payments-prod"
  folder_id       = "folders/333333333333"
  billing_account = "000000-000000-000000"
}

run "defaults_are_safe" {
  command = plan

  assert {
    condition     = google_project.workload.auto_create_network == false && google_project.workload.deletion_policy == "PREVENT"
    error_message = "No default network, and no accidental destroy."
  }

  assert {
    condition     = length(google_billing_budget.workload) == 0 && length(google_compute_shared_vpc_service_project.workload) == 0
    error_message = "Budget and Shared VPC are opt-in for the module."
  }
}

run "budget_warns_before_the_money_is_gone" {
  command = plan

  variables {
    monthly_budget = 500
  }

  assert {
    condition     = google_billing_budget.workload[0].amount[0].specified_amount[0].units == "500"
    error_message = "The budget amount must match the input."
  }

  assert {
    condition     = contains(google_billing_budget.workload[0].threshold_rules[*].spend_basis, "FORECASTED_SPEND") && min(google_billing_budget.workload[0].threshold_rules[*].threshold_percent...) <= 0.5
    error_message = "Warn early, and on the forecast too."
  }
}

run "shared_vpc_turns_on_compute" {
  command = plan

  variables {
    attach_shared_vpc          = true
    shared_vpc_host_project_id = "acme-network-ab12"
  }

  assert {
    condition     = contains(keys(google_project_service.workload), "compute.googleapis.com") && google_compute_shared_vpc_service_project.workload[0].host_project == "acme-network-ab12"
    error_message = "Attaching to the Shared VPC needs the Compute Engine API."
  }
}

run "long_names_are_rejected" {
  command = plan

  variables {
    name = "this-project-name-is-far-too-long"
  }

  expect_failures = [var.name]
}
