output "dashboard" {
  value = "https://console.cloud.google.com/monitoring/dashboards/builder/${element(split("/", google_monitoring_dashboard.platform.id), 3)}?project=${var.project_id}"
}

output "alert_policy" {
  value = google_monitoring_alert_policy.air_backlog.name
}

output "budget" {
  value = google_billing_budget.platform.display_name
}
