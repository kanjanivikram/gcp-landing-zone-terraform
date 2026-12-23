mock_provider "google" {}
mock_provider "random" {}
mock_provider "time" {}

variables {
  folder_id       = "folders/222222222222"
  billing_account = "000000-000000-000000"
  project_prefix  = "acme"
  subnets = {
    workloads-us-central1 = {
      region           = "us-central1"
      cidr             = "10.0.0.0/20"
      secondary_ranges = { pods = "10.4.0.0/14", services = "10.8.0.0/20" }
    }
  }
}

run "no_way_to_the_internet" {
  command = plan

  assert {
    condition     = google_compute_network.main.delete_default_routes_on_create && google_compute_network.main.auto_create_subnetworks == false
    error_message = "The default internet route and auto-created subnets must not exist."
  }

  assert {
    condition     = google_compute_route.restricted_apis.dest_range == "199.36.153.4/30"
    error_message = "The only route out must be the restricted Google APIs range."
  }

  assert {
    condition     = google_compute_network_firewall_policy_rule.deny_egress.action == "deny" && google_compute_network_firewall_policy_rule.deny_egress.enable_logging
    error_message = "Everything else must be denied, and the attempts logged."
  }

  assert {
    condition = google_compute_network_firewall_policy_rule.deny_egress.priority > max(
      google_compute_network_firewall_policy_rule.allow_restricted_apis.priority,
      google_compute_network_firewall_policy_rule.delegate_internal.priority,
    )
    error_message = "The deny rule must be evaluated last. Lower numbers win."
  }

  assert {
    condition     = google_compute_network.main.network_firewall_policy_enforcement_order == "BEFORE_CLASSIC_FIREWALL"
    error_message = "A team's own firewall rule must not be able to override the baseline."
  }
}

run "google_apis_resolve_to_the_restricted_vip" {
  command = plan

  assert {
    condition     = alltrue([for r in google_dns_record_set.restricted_vip : toset(r.rrdatas) == toset(["199.36.153.4", "199.36.153.5", "199.36.153.6", "199.36.153.7"])])
    error_message = "All private API zones must resolve to the restricted VIP. private.googleapis.com bypasses the perimeter."
  }

  assert {
    condition     = google_dns_record_set.wildcard["googleapis"].name == "*.googleapis.com." && tolist(google_dns_record_set.wildcard["googleapis"].rrdatas) == tolist(["restricted.googleapis.com."])
    error_message = "*.googleapis.com must point at restricted.googleapis.com."
  }
}

run "admin_access_only_through_iap" {
  command = plan

  assert {
    condition     = tolist(google_compute_network_firewall_policy_rule.allow_iap.match[0].src_ip_ranges) == tolist(["35.235.240.0/20"])
    error_message = "SSH and RDP must only come from Identity-Aware Proxy (CIS 3.6, 3.7, 3.12)."
  }
}

run "network_activity_is_logged" {
  command = plan

  assert {
    condition     = alltrue([for s in google_compute_subnetwork.main : length(s.log_config) == 1 && s.private_ip_google_access])
    error_message = "Every subnet needs flow logs (CIS 3.10) and Private Google Access."
  }

  assert {
    condition     = google_dns_policy.logging.enable_logging
    error_message = "DNS query logging must be on (CIS 2.13)."
  }
}

run "bad_cidr_is_rejected" {
  command = plan

  variables {
    subnets = { broken = { region = "us-central1", cidr = "10.0.0.0" } }
  }

  expect_failures = [var.subnets]
}
