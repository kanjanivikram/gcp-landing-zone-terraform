output "alert_names" {
  description = "Display names of the alert policies."
  value       = sort([for a in google_monitoring_alert_policy.alert : a.display_name])
}

output "notification_channel" {
  description = "Notification channel that receives the alerts."
  value       = google_monitoring_notification_channel.security.name
}
