locals {
  org_parent = "organizations/${var.org_id}"

  audit_log_filter = join(" OR ", [
    "logName:\"logs/cloudaudit.googleapis.com%2Factivity\"",
    "logName:\"logs/cloudaudit.googleapis.com%2Fsystem_event\"",
    "logName:\"logs/cloudaudit.googleapis.com%2Fpolicy\"",
    "logName:\"logs/cloudaudit.googleapis.com%2Faccess_transparency\"",
  ])

  common_labels = {
    managed_by = "terraform"
    component  = "landing-zone"
  }
}
