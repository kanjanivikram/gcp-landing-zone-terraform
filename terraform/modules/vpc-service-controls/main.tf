# ---------------------------------------------------------------------------
# VPC Service Controls: data exfiltration perimeter around regulated data
# and AI services. Starts in dry-run so violations are logged, not blocked.
# ---------------------------------------------------------------------------

locals {
  access_policy_id = var.access_policy_id != null ? var.access_policy_id : google_access_context_manager_access_policy.main[0].name
  resources        = [for n in var.project_numbers : "projects/${n}"]

  # The perimeter also stops the organization's own log sink and Terraform.
  # These rules let them in; every other caller stays out.
  ingress_rules = merge(
    var.log_sink == null ? {} : {
      audit-log-sink = {
        identities = [var.log_sink.writer_identity]
        resources  = ["projects/${var.log_sink.project_number}"]
        service    = "logging.googleapis.com"
      }
    },
    length(var.trusted_identities) == 0 ? {} : {
      trusted-identities = {
        identities = var.trusted_identities
        resources  = ["*"]
        service    = "*"
      }
    },
  )
}

resource "google_access_context_manager_access_policy" "main" {
  count = var.access_policy_id == null ? 1 : 0

  parent = "organizations/${var.org_id}"
  title  = "${var.name_prefix}-access-policy"
  scopes = var.scope_folder == null ? null : [var.scope_folder]
}

resource "google_access_context_manager_service_perimeter" "regulated" {
  # Perimeter names allow only letters, digits and underscores, so hyphens in the prefix are replaced.
  parent                    = "accessPolicies/${local.access_policy_id}"
  name                      = "accessPolicies/${local.access_policy_id}/servicePerimeters/${replace(var.name_prefix, "-", "_")}_regulated"
  title                     = "${var.name_prefix}-regulated"
  perimeter_type            = "PERIMETER_TYPE_REGULAR"
  use_explicit_dry_run_spec = true

  # The dry-run rules are always here, and enforcing adds "status" next to them.
  # Swapping one for the other fails: the provider empties "spec" instead of
  # removing it, and the API rejects an empty one.
  spec {
    resources           = local.resources
    restricted_services = var.restricted_services

    vpc_accessible_services {
      enable_restriction = true
      allowed_services   = concat(["RESTRICTED-SERVICES"], var.accessible_services)
    }

    dynamic "ingress_policies" {
      for_each = local.ingress_rules
      content {
        title = ingress_policies.key

        ingress_from {
          identities = ingress_policies.value.identities

          sources {
            access_level = "*"
          }
        }

        ingress_to {
          resources = ingress_policies.value.resources

          operations {
            service_name = ingress_policies.value.service

            # A service name of * already covers every method.
            dynamic "method_selectors" {
              for_each = ingress_policies.value.service == "*" ? [] : ["*"]
              content {
                method = method_selectors.value
              }
            }
          }
        }
      }
    }
  }

  dynamic "status" {
    for_each = var.dry_run ? [] : [1]
    content {
      resources           = local.resources
      restricted_services = var.restricted_services

      vpc_accessible_services {
        enable_restriction = true
        allowed_services   = concat(["RESTRICTED-SERVICES"], var.accessible_services)
      }

      dynamic "ingress_policies" {
        for_each = local.ingress_rules
        content {
          title = ingress_policies.key

          ingress_from {
            identities = ingress_policies.value.identities

            sources {
              access_level = "*"
            }
          }

          ingress_to {
            resources = ingress_policies.value.resources

            operations {
              service_name = ingress_policies.value.service

              # A service name of * already covers every method.
              dynamic "method_selectors" {
                for_each = ingress_policies.value.service == "*" ? [] : ["*"]
                content {
                  method = method_selectors.value
                }
              }
            }
          }
        }
      }
    }
  }
}
