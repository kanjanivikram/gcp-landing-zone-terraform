# Shared VPC host project. Workloads get private IPs, reach Google APIs only
# through the restricted VIP that VPC Service Controls protects, and have no
# route to the internet.

locals {
  restricted_vip_range = "199.36.153.4/30"
  restricted_vip_ips   = ["199.36.153.4", "199.36.153.5", "199.36.153.6", "199.36.153.7"]

  # Send these domains to the restricted VIP. Everything under each domain is a
  # CNAME to the target, and the target resolves to the four addresses above.
  private_api_zones = {
    googleapis = { domain = "googleapis.com.", target = "restricted.googleapis.com." }
    gcr        = { domain = "gcr.io.", target = "gcr.io." }
    pkg-dev    = { domain = "pkg.dev.", target = "pkg.dev." }
  }

  private_ranges      = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
  iap_range           = "35.235.240.0/20"
  health_check_ranges = ["35.191.0.0/16", "130.211.0.0/22"]
}

# ---------------------------------------------------------------------------
# Host project
# ---------------------------------------------------------------------------

resource "random_id" "suffix" {
  byte_length = 2
}

resource "google_project" "network" {
  #checkov:skip=CKV2_GCP_5:Audit logging is set for every project at once, on the organization or folder, in modules/central-logging

  name                = "${var.project_prefix}-network"
  project_id          = "${var.project_prefix}-network-${random_id.suffix.hex}"
  folder_id           = var.folder_id
  billing_account     = var.billing_account
  auto_create_network = false
  deletion_policy     = var.deletion_protection ? "PREVENT" : "DELETE"
  labels              = var.labels
}

resource "google_project_service" "network" {
  for_each = toset(["compute.googleapis.com", "dns.googleapis.com"])

  project            = google_project.network.project_id
  service            = each.key
  disable_on_destroy = false
}

# APIs in a new project can refuse calls for a few minutes after they're on.
resource "time_sleep" "apis" {
  create_duration = "300s"

  depends_on = [google_project_service.network]
}

resource "google_compute_shared_vpc_host_project" "main" {
  project = google_project.network.project_id

  depends_on = [time_sleep.apis]
}

# ---------------------------------------------------------------------------
# Network, subnets and the only route out
# ---------------------------------------------------------------------------

resource "google_compute_network" "main" {
  #checkov:skip=CKV2_GCP_18:Rules live in the network firewall policy below, which is evaluated before VPC firewall rules

  project                                   = google_project.network.project_id
  name                                      = "shared-vpc"
  auto_create_subnetworks                   = false
  delete_default_routes_on_create           = true
  routing_mode                              = "GLOBAL"
  network_firewall_policy_enforcement_order = "BEFORE_CLASSIC_FIREWALL"

  depends_on = [time_sleep.apis]
}

resource "google_compute_subnetwork" "main" {
  for_each = var.subnets

  project                  = google_project.network.project_id
  name                     = each.key
  region                   = each.value.region
  network                  = google_compute_network.main.id
  ip_cidr_range            = each.value.cidr
  private_ip_google_access = true

  dynamic "secondary_ip_range" {
    for_each = each.value.secondary_ranges
    content {
      range_name    = secondary_ip_range.key
      ip_cidr_range = secondary_ip_range.value
    }
  }

  log_config {
    aggregation_interval = "INTERVAL_5_SEC"
    flow_sampling        = 0.5
    metadata             = "INCLUDE_ALL_METADATA"
  }
}

# The next hop is called an internet gateway, but traffic to this range stays
# on Google's network.
resource "google_compute_route" "restricted_apis" {
  project          = google_project.network.project_id
  name             = "restricted-google-apis"
  network          = google_compute_network.main.name
  dest_range       = local.restricted_vip_range
  next_hop_gateway = "default-internet-gateway"
}

# ---------------------------------------------------------------------------
# Private DNS for Google APIs, with query logging
# ---------------------------------------------------------------------------

resource "google_dns_managed_zone" "private_apis" {
  for_each = local.private_api_zones

  project     = google_project.network.project_id
  name        = each.key
  dns_name    = each.value.domain
  description = "Sends ${each.value.domain} to the restricted Google APIs VIP"
  visibility  = "private"
  labels      = var.labels

  private_visibility_config {
    networks {
      network_url = google_compute_network.main.id
    }
  }

  depends_on = [time_sleep.apis]
}

resource "google_dns_record_set" "restricted_vip" {
  for_each = local.private_api_zones

  project      = google_project.network.project_id
  managed_zone = google_dns_managed_zone.private_apis[each.key].name
  name         = each.value.target
  type         = "A"
  ttl          = 300
  rrdatas      = local.restricted_vip_ips
}

resource "google_dns_record_set" "wildcard" {
  for_each = local.private_api_zones

  project      = google_project.network.project_id
  managed_zone = google_dns_managed_zone.private_apis[each.key].name
  name         = "*.${each.value.domain}"
  type         = "CNAME"
  ttl          = 300
  rrdatas      = [each.value.target]
}

resource "google_dns_policy" "logging" {
  project        = google_project.network.project_id
  name           = "query-logging"
  enable_logging = true

  networks {
    network_url = google_compute_network.main.id
  }

  depends_on = [time_sleep.apis]
}

# ---------------------------------------------------------------------------
# Firewall policy: evaluated before any VPC firewall rule a team adds
# ---------------------------------------------------------------------------

resource "google_compute_network_firewall_policy" "baseline" {
  project     = google_project.network.project_id
  name        = "baseline"
  description = "Default-deny egress with the few paths every workload needs"

  depends_on = [time_sleep.apis]
}

resource "google_compute_network_firewall_policy_association" "baseline" {
  project           = google_project.network.project_id
  name              = "baseline"
  firewall_policy   = google_compute_network_firewall_policy.baseline.name
  attachment_target = google_compute_network.main.id
}

resource "google_compute_network_firewall_policy_rule" "allow_restricted_apis" {
  project         = google_project.network.project_id
  firewall_policy = google_compute_network_firewall_policy.baseline.name
  rule_name       = "allow-restricted-google-apis"
  description     = "Google APIs, only through the VIP that VPC Service Controls protects"
  priority        = 1000
  direction       = "EGRESS"
  action          = "allow"

  match {
    dest_ip_ranges = [local.restricted_vip_range]

    layer4_configs {
      ip_protocol = "tcp"
      ports       = ["443"]
    }
  }
}

resource "google_compute_network_firewall_policy_rule" "delegate_internal" {
  project         = google_project.network.project_id
  firewall_policy = google_compute_network_firewall_policy.baseline.name
  rule_name       = "delegate-internal-egress"
  description     = "Traffic between private ranges is decided by the VPC firewall rules that workload teams own"
  priority        = 1100
  direction       = "EGRESS"
  action          = "goto_next"

  match {
    dest_ip_ranges = local.private_ranges

    layer4_configs {
      ip_protocol = "all"
    }
  }
}

resource "google_compute_network_firewall_policy_rule" "allow_iap" {
  project         = google_project.network.project_id
  firewall_policy = google_compute_network_firewall_policy.baseline.name
  rule_name       = "allow-iap-admin"
  description     = "SSH and RDP only through Identity-Aware Proxy, so every session is authenticated and logged"
  priority        = 1200
  direction       = "INGRESS"
  action          = "allow"
  enable_logging  = true

  match {
    src_ip_ranges = [local.iap_range]

    layer4_configs {
      ip_protocol = "tcp"
      ports       = ["22", "3389"]
    }
  }
}

resource "google_compute_network_firewall_policy_rule" "allow_health_checks" {
  project         = google_project.network.project_id
  firewall_policy = google_compute_network_firewall_policy.baseline.name
  rule_name       = "allow-health-checks"
  description     = "Google Cloud load balancer health checks"
  priority        = 1300
  direction       = "INGRESS"
  action          = "allow"

  match {
    src_ip_ranges = local.health_check_ranges

    layer4_configs {
      ip_protocol = "tcp"
    }
  }
}

resource "google_compute_network_firewall_policy_rule" "deny_egress" {
  project         = google_project.network.project_id
  firewall_policy = google_compute_network_firewall_policy.baseline.name
  rule_name       = "deny-all-egress"
  description     = "Nothing else leaves. Logged, so blocked attempts are visible"
  priority        = 65000
  direction       = "EGRESS"
  action          = "deny"
  enable_logging  = true

  match {
    dest_ip_ranges = ["0.0.0.0/0"]

    layer4_configs {
      ip_protocol = "all"
    }
  }
}
