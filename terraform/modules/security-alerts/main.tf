# Alerts on changes that weaken security, read from the central audit bucket so
# one set of alerts covers every project. CIS numbers refer to the CIS Google
# Cloud Platform Foundation Benchmark v5.0.0.

locals {
  alerts = {
    project-ownership-change = {
      title    = "Project owner added or removed"
      control  = "CIS 2.5"
      severity = "CRITICAL"
      filter   = "(protoPayload.serviceName=\"cloudresourcemanager.googleapis.com\" AND (ProjectOwnership OR projectOwnerInvitee)) OR (protoPayload.serviceData.policyDelta.bindingDeltas.role=\"roles/owner\" AND (protoPayload.serviceData.policyDelta.bindingDeltas.action=\"ADD\" OR protoPayload.serviceData.policyDelta.bindingDeltas.action=\"REMOVE\"))"
      response = "Confirm the change with the person named below. If nobody expected it, remove the Owner grant and suspend the account that made it."
    }
    audit-config-change = {
      title    = "Audit logging configuration changed"
      control  = "CIS 2.6"
      severity = "CRITICAL"
      filter   = "protoPayload.methodName=\"SetIamPolicy\" AND protoPayload.serviceData.policyDelta.auditConfigDeltas:*"
      response = "Attackers turn logging off first. Run terraform plan to see what drifted, then terraform apply to restore it."
    }
    custom-role-change = {
      title    = "Custom IAM role changed"
      control  = "CIS 2.7"
      severity = "WARNING"
      filter   = "resource.type=\"iam_role\" AND (protoPayload.methodName=\"google.iam.admin.v1.CreateRole\" OR protoPayload.methodName=\"google.iam.admin.v1.UpdateRole\" OR protoPayload.methodName=\"google.iam.admin.v1.DeleteRole\")"
      response = "Check which permissions were added. Look for setIamPolicy, actAs and getAccessToken."
    }
    firewall-change = {
      title    = "Firewall rule or policy changed"
      control  = "CIS 2.8"
      severity = "ERROR"
      filter   = "(resource.type=\"gce_firewall_rule\" AND (protoPayload.methodName:\"compute.firewalls.insert\" OR protoPayload.methodName:\"compute.firewalls.patch\" OR protoPayload.methodName:\"compute.firewalls.delete\")) OR (log_id(\"cloudaudit.googleapis.com/activity\") AND protoPayload.methodName=~\"irewallPolicies\\.\")"
      response = "Check for new rules open to 0.0.0.0/0 and for removed deny rules."
    }
    route-change = {
      title    = "VPC route changed"
      control  = "CIS 2.9"
      severity = "ERROR"
      filter   = "resource.type=\"gce_route\" AND (protoPayload.methodName:\"compute.routes.insert\" OR protoPayload.methodName:\"compute.routes.delete\")"
      response = "A new default route gives private workloads a way to the internet. Remove it unless it was planned."
    }
    network-change = {
      title    = "VPC network or peering changed"
      control  = "CIS 2.10"
      severity = "ERROR"
      filter   = "resource.type=\"gce_network\" AND (protoPayload.methodName:\"compute.networks.insert\" OR protoPayload.methodName:\"compute.networks.patch\" OR protoPayload.methodName:\"compute.networks.delete\" OR protoPayload.methodName:\"compute.networks.addPeering\" OR protoPayload.methodName:\"compute.networks.removePeering\")"
      response = "Check that any new peering points at a network your organization owns."
    }
    storage-iam-change = {
      title    = "Cloud Storage bucket permissions changed"
      control  = "CIS 2.11"
      severity = "WARNING"
      filter   = "resource.type=\"gcs_bucket\" AND protoPayload.methodName=\"storage.setIamPermissions\""
      response = "Check for grants to allUsers, allAuthenticatedUsers or accounts outside your organization."
    }
    sql-config-change = {
      title    = "Cloud SQL instance configuration changed"
      control  = "CIS 2.12"
      severity = "WARNING"
      filter   = "protoPayload.methodName=\"cloudsql.instances.update\""
      response = "Check authorized networks, public IP, SSL mode and backup settings."
    }
    org-policy-change = {
      title    = "Organization policy guardrail changed"
      control  = "Landing zone"
      severity = "CRITICAL"
      filter   = "protoPayload.serviceName=\"orgpolicy.googleapis.com\" AND protoPayload.methodName=~\"(Create|Update|Delete)(Policy|CustomConstraint)$\""
      response = "Run terraform plan to see which guardrail moved, then terraform apply to restore it."
    }
    perimeter-change = {
      title    = "VPC Service Controls perimeter changed"
      control  = "Landing zone"
      severity = "CRITICAL"
      filter   = "protoPayload.serviceName=\"accesscontextmanager.googleapis.com\" AND log_id(\"cloudaudit.googleapis.com/activity\")"
      response = "Check for removed projects, removed APIs or new egress rules. Any of them can open a path to copy data out."
    }
    kms-key-destruction = {
      title    = "Encryption key version disabled or scheduled for destruction"
      control  = "Landing zone"
      severity = "CRITICAL"
      filter   = "protoPayload.serviceName=\"cloudkms.googleapis.com\" AND (protoPayload.methodName=~\"DestroyCryptoKeyVersion$\" OR protoPayload.methodName=~\"UpdateCryptoKeyVersion$\")"
      response = "Restore the key version now: gcloud kms keys versions restore. After the waiting period the data it protects is gone for good."
    }
    log-pipeline-change = {
      title    = "Audit log sink or bucket changed"
      control  = "Landing zone"
      severity = "CRITICAL"
      filter   = "protoPayload.serviceName=\"logging.googleapis.com\" AND protoPayload.methodName=~\"(Update|Delete)(Sink|Bucket)(Async)?$\""
      response = "Check that the central sink still exists and still points at the central bucket."
    }
    service-account-key-created = {
      title    = "Service account key created"
      control  = "Landing zone"
      severity = "ERROR"
      filter   = "protoPayload.methodName=\"google.iam.admin.v1.CreateServiceAccountKey\""
      response = "Keys are blocked by policy, so this means an exception exists somewhere. Delete the key and find the exception."
    }
  }
}

resource "google_project_service" "monitoring" {
  project            = var.project_id
  service            = "monitoring.googleapis.com"
  disable_on_destroy = false
}

resource "time_sleep" "api" {
  create_duration = "120s"

  depends_on = [google_project_service.monitoring]
}

resource "google_monitoring_notification_channel" "security" {
  project      = var.project_id
  display_name = "Security team"
  type         = "email"
  user_labels  = var.labels

  labels = {
    email_address = var.email
  }

  depends_on = [time_sleep.api]
}

# bucket_name makes these count every log in the central bucket. Without it, a
# metric only sees logs from its own project and would miss everything else.
resource "google_logging_metric" "alert" {
  for_each = local.alerts

  project     = var.project_id
  name        = "security-${each.key}"
  description = "${each.value.title} (${each.value.control})"
  bucket_name = var.bucket_id
  filter      = each.value.filter

  metric_descriptor {
    metric_kind = "DELTA"
    value_type  = "INT64"
    unit        = "1"

    labels {
      key         = "principal"
      value_type  = "STRING"
      description = "Who made the change"
    }
  }

  label_extractors = {
    principal = "EXTRACT(protoPayload.authenticationInfo.principalEmail)"
  }
}

# Cloud Monitoring rejects an alert on a metric it hasn't seen yet.
resource "time_sleep" "metrics" {
  create_duration = "60s"

  depends_on = [google_logging_metric.alert]
}

resource "google_monitoring_alert_policy" "alert" {
  for_each = local.alerts

  project               = var.project_id
  display_name          = "[${each.value.control}] ${each.value.title}"
  combiner              = "OR"
  severity              = each.value.severity
  notification_channels = [google_monitoring_notification_channel.security.name]
  user_labels           = var.labels

  conditions {
    display_name = each.value.title

    condition_threshold {
      filter          = "resource.type=\"logging_bucket\" AND metric.type=\"logging.googleapis.com/user/${google_logging_metric.alert[each.key].name}\""
      comparison      = "COMPARISON_GT"
      threshold_value = 0
      duration        = "0s"

      aggregations {
        alignment_period     = "300s"
        per_series_aligner   = "ALIGN_DELTA"
        cross_series_reducer = "REDUCE_SUM"
        group_by_fields      = ["metric.label.principal", "resource.label.source_resource_container"]
      }

      trigger {
        count = 1
      }
    }
  }

  alert_strategy {
    auto_close = "86400s"
  }

  documentation {
    mime_type = "text/markdown"
    subject   = each.value.title
    content   = <<-EOT
      **Who:** $${metric.label.principal}
      **Where:** $${resource.label.source_resource_container}

      **What to do:** ${each.value.response}

      Metric filter: `security-${each.key}` on the central audit log bucket.
    EOT
  }

  depends_on = [time_sleep.metrics]
}
