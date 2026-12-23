mock_provider "google" {}
mock_provider "time" {}

variables {
  project_id = "acme-logging-ab12"
  bucket_id  = "projects/acme-logging-ab12/locations/us/buckets/org-audit-logs"
  email      = "security@example.com"
}

run "every_cis_alert_exists" {
  command = plan

  assert {
    condition = length(setsubtract(
      [for n in range(5, 13) : "CIS 2.${n}"],
      [for a in local.alerts : a.control],
    )) == 0
    error_message = "CIS 2.5 to 2.12 each need an alert."
  }

  assert {
    condition     = length(google_monitoring_alert_policy.alert) == length(google_logging_metric.alert) && length(google_logging_metric.alert) == 13
    error_message = "Every metric needs its alert policy."
  }
}

run "metrics_see_every_project" {
  command = plan

  assert {
    condition     = alltrue([for m in google_logging_metric.alert : m.bucket_name == var.bucket_id])
    error_message = "Without bucket_name a metric only counts logs from the logging project and misses the rest of the organization."
  }

  assert {
    condition     = alltrue([for a in google_monitoring_alert_policy.alert : strcontains(a.conditions[0].condition_threshold[0].filter, "resource.type=\"logging_bucket\"")])
    error_message = "Bucket-scoped metrics are written under logging_bucket. Any other resource type never fires."
  }
}

run "one_event_is_enough" {
  command = plan

  assert {
    condition     = alltrue([for a in google_monitoring_alert_policy.alert : a.conditions[0].condition_threshold[0].threshold_value == 0 && a.conditions[0].condition_threshold[0].duration == "0s"])
    error_message = "A single change must alert right away."
  }

  assert {
    condition     = alltrue([for a in google_monitoring_alert_policy.alert : strcontains(a.documentation[0].content, "What to do")])
    error_message = "Every alert must tell the person on call what to do."
  }
}

# Method names as they appear in real audit logs. Cloud Logging writes a
# different one when the same change is made with the asynchronous call.
run "log_bucket_changes_are_seen_both_ways" {
  command = plan

  assert {
    condition = alltrue([
      for method in ["DeleteSink", "UpdateBucket", "UpdateBucketAsync"] :
      can(regex(regex("methodName=~\"([^\"]+)\"", local.alerts["log-pipeline-change"].filter)[0], "google.logging.v2.ConfigServiceV2.${method}"))
    ])
    error_message = "Someone could shorten audit log retention without an alert."
  }
}

run "bucket_id_format_is_checked" {
  command = plan

  variables {
    bucket_id = "org-audit-logs"
  }

  expect_failures = [var.bucket_id]
}
