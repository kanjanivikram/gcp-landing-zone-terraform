# ---------------------------------------------------------------------------
# VPC Service Controls: data exfiltration perimeter around regulated data
# and AI services. Starts in dry-run so violations are logged, not blocked.
# ---------------------------------------------------------------------------

resource "google_access_context_manager_access_policy" "main" {
  count = var.enable_vpc_service_controls && var.access_policy_id == null ? 1 : 0

  parent = local.org_parent
  title  = "${var.project_prefix}-access-policy"
}

resource "google_access_context_manager_service_perimeter" "regulated" {
  count = var.enable_vpc_service_controls ? 1 : 0

  # Perimeter names allow only letters, digits and underscores, so hyphens in the prefix are replaced.
  parent                    = "accessPolicies/${local.access_policy_id}"
  name                      = "accessPolicies/${local.access_policy_id}/servicePerimeters/${replace(var.project_prefix, "-", "_")}_regulated"
  title                     = "${var.project_prefix}-regulated"
  perimeter_type            = "PERIMETER_TYPE_REGULAR"
  use_explicit_dry_run_spec = var.vpc_sc_dry_run

  dynamic "spec" {
    for_each = var.vpc_sc_dry_run ? [1] : []
    content {
      resources           = local.perimeter_resources
      restricted_services = var.vpc_sc_restricted_services

      vpc_accessible_services {
        enable_restriction = true
        allowed_services   = ["RESTRICTED-SERVICES"]
      }
    }
  }

  dynamic "status" {
    for_each = var.vpc_sc_dry_run ? [] : [1]
    content {
      resources           = local.perimeter_resources
      restricted_services = var.vpc_sc_restricted_services

      vpc_accessible_services {
        enable_restriction = true
        allowed_services   = ["RESTRICTED-SERVICES"]
      }
    }
  }
}
