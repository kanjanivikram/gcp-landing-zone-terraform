locals {
  org_parent = "organizations/${var.org_id}"

  audit_log_types = concat(
    ["activity", "system_event", "policy", "access_transparency"],
    var.enable_data_access_logs ? ["data_access"] : [],
  )

  audit_log_filter = join(" OR ", [
    for t in local.audit_log_types : "logName:\"logs/cloudaudit.googleapis.com%2F${t}\""
  ])

  access_policy_id = var.access_policy_id != null ? var.access_policy_id : try(google_access_context_manager_access_policy.main[0].name, "")

  perimeter_resources = concat(
    ["projects/${google_project.logging.number}"],
    [for n in var.vpc_sc_project_numbers : "projects/${n}"],
  )

  common_labels = {
    managed_by = "terraform"
    component  = "landing-zone"
    data_class = "restricted"
  }
}
