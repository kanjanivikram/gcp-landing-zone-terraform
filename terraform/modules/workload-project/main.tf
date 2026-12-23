# One workload project with a budget, the right labels and, when a host project
# is given, a connection to the Shared VPC.

locals {
  apis = setunion(var.apis, var.attach_shared_vpc ? ["compute.googleapis.com"] : [])
}

resource "random_id" "suffix" {
  byte_length = 2
}

resource "google_project" "workload" {
  #checkov:skip=CKV2_GCP_5:Audit logging is set for every project at once, on the organization or folder, in modules/central-logging

  name                = var.name
  project_id          = "${var.name}-${random_id.suffix.hex}"
  folder_id           = var.folder_id
  billing_account     = var.billing_account
  auto_create_network = false
  deletion_policy     = var.deletion_protection ? "PREVENT" : "DELETE"
  labels              = var.labels
}

resource "google_project_service" "workload" {
  for_each = local.apis

  project            = google_project.workload.project_id
  service            = each.key
  disable_on_destroy = false
}

# The Compute Engine API in a new project can refuse calls for a few minutes.
resource "time_sleep" "apis" {
  count = var.attach_shared_vpc ? 1 : 0

  create_duration = "300s"

  depends_on = [google_project_service.workload]
}

resource "google_compute_shared_vpc_service_project" "workload" {
  count = var.attach_shared_vpc ? 1 : 0

  host_project    = var.shared_vpc_host_project_id
  service_project = google_project.workload.project_id

  depends_on = [time_sleep.apis]
}

resource "google_billing_budget" "workload" {
  count = var.monthly_budget == null ? 0 : 1

  billing_account = var.billing_account
  display_name    = "${var.name} monthly budget"

  budget_filter {
    projects = ["projects/${google_project.workload.number}"]
  }

  amount {
    specified_amount {
      units = tostring(var.monthly_budget)
    }
  }

  dynamic "threshold_rules" {
    for_each = [0.5, 0.9, 1.0]
    content {
      threshold_percent = threshold_rules.value
    }
  }

  threshold_rules {
    threshold_percent = 1.0
    spend_basis       = "FORECASTED_SPEND"
  }
}
