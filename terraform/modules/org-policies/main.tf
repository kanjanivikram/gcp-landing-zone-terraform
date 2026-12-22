# ---------------------------------------------------------------------------
# Organization policy guardrails
# ---------------------------------------------------------------------------

resource "google_org_policy_policy" "boolean" {
  for_each = var.boolean_constraints

  name   = "${var.parent}/policies/${each.key}"
  parent = var.parent

  spec {
    rules {
      enforce = "TRUE"
    }
  }
}

# No VM may have an external IP address.
resource "google_org_policy_policy" "vm_external_ip" {
  name   = "${var.parent}/policies/compute.vmExternalIpAccess"
  parent = var.parent

  spec {
    rules {
      deny_all = "TRUE"
    }
  }
}

# Data residency: resources may only be created in approved locations.
resource "google_org_policy_policy" "resource_locations" {
  count = length(var.allowed_locations) > 0 ? 1 : 0

  name   = "${var.parent}/policies/gcp.resourceLocations"
  parent = var.parent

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

  name   = "${var.parent}/policies/iam.allowedPolicyMemberDomains"
  parent = var.parent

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

  name   = "${var.parent}/policies/gcp.restrictNonCmekServices"
  parent = var.parent

  spec {
    rules {
      values {
        denied_values = var.cmek_required_services
      }
    }
  }
}
