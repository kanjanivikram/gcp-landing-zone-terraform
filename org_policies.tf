# ---------------------------------------------------------------------------
# Organization policy guardrails
# ---------------------------------------------------------------------------

resource "google_org_policy_policy" "boolean" {
  for_each = var.boolean_org_policies

  name   = "${local.org_parent}/policies/${each.key}"
  parent = local.org_parent

  spec {
    rules {
      enforce = "TRUE"
    }
  }
}

# No VM in the organization may have an external IP address.
resource "google_org_policy_policy" "vm_external_ip" {
  name   = "${local.org_parent}/policies/compute.vmExternalIpAccess"
  parent = local.org_parent

  spec {
    rules {
      deny_all = "TRUE"
    }
  }
}

# Data residency: resources may only be created in approved locations.
resource "google_org_policy_policy" "resource_locations" {
  count = length(var.allowed_locations) > 0 ? 1 : 0

  name   = "${local.org_parent}/policies/gcp.resourceLocations"
  parent = local.org_parent

  spec {
    rules {
      values {
        allowed_values = var.allowed_locations
      }
    }
  }
}

# Domain-restricted sharing: IAM grants only to identities from your own Cloud Identity customers.
resource "google_org_policy_policy" "allowed_member_domains" {
  count = length(var.allowed_customer_ids) > 0 ? 1 : 0

  name   = "${local.org_parent}/policies/iam.allowedPolicyMemberDomains"
  parent = local.org_parent

  spec {
    rules {
      values {
        allowed_values = var.allowed_customer_ids
      }
    }
  }
}

# Require CMEK for the listed services (for example BigQuery, Cloud Storage, Vertex AI).
resource "google_org_policy_policy" "require_cmek" {
  count = length(var.cmek_required_services) > 0 ? 1 : 0

  name   = "${local.org_parent}/policies/gcp.restrictNonCmekServices"
  parent = local.org_parent

  spec {
    rules {
      values {
        denied_values = var.cmek_required_services
      }
    }
  }
}
