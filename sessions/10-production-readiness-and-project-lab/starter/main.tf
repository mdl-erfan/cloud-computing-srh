locals {
  labels = {
    course  = "cloud-computing-srh"
    session = "10"
  }

  # The subscription that writes air events into BigQuery (session 6). Greenleaf's
  # design has no Dataflow (ADR 001), so this is the path that keeps the ops view
  # fresh. If BigQuery writes fail, messages pile up here and the alert fires.
  subscription = "air-events-to-bigquery"
}

data "google_project" "this" {}

resource "google_project_service" "services" {
  for_each = toset([
    "monitoring.googleapis.com",
    "billingbudgets.googleapis.com",
  ])
  service            = each.value
  disable_on_destroy = false
}

# ------------------------------------------------------------- who to tell

resource "google_monitoring_notification_channel" "email" {
  display_name = "Freight platform: email"
  type         = "email"
  labels = {
    email_address = var.alert_email
  }
  user_labels = local.labels
  depends_on  = [google_project_service.services]
}

# ------------------------------------------------------------------- alert

# Freshness, measured where it breaks first: if nothing reads the air events,
# they wait in the subscription, and the oldest one gets older every minute.
resource "google_monitoring_alert_policy" "air_backlog" {
  display_name = "Air events are waiting too long"
  combiner     = "OR"

  conditions {
    display_name = "Oldest unread air event is older than ${var.alert_after_minutes} min"

    condition_threshold {
      filter          = "resource.type = \"pubsub_subscription\" AND resource.labels.subscription_id = \"${local.subscription}\" AND metric.type = \"pubsub.googleapis.com/subscription/oldest_unacked_message_age\""
      comparison      = "COMPARISON_GT"
      threshold_value = var.alert_after_minutes * 60 # the metric is in seconds
      duration        = "60s"                        # over the line for a minute, not one blip

      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_MAX"
      }

      trigger {
        count = 1
      }
    }
  }

  # What the person who gets the email should do first.
  documentation {
    mime_type = "text/markdown"
    content   = <<-EOT
      Air events are arriving but are not reaching BigQuery, so the ops view is going stale.
      1. Is the subscription still attached? `gcloud pubsub subscriptions describe ${local.subscription}`
      2. Look for write errors (schema mismatch, permissions) in the subscription's metrics and in the dead-letter topic.
      3. After fixing, check `freight.air_events_raw` for the newest `publish_time`.
    EOT
  }

  alert_strategy {
    auto_close = "1800s"
  }

  notification_channels = [google_monitoring_notification_channel.email.id]
  user_labels           = local.labels
}

# --------------------------------------------------------------- dashboard

resource "google_monitoring_dashboard" "platform" {
  # Positions of 0 are left out, and targetAxis is set, because the API
  # stores them that way; otherwise every plan would show a change.
  dashboard_json = jsonencode({
    displayName = "Freight platform"
    mosaicLayout = {
      columns = 12
      tiles = [
        {
          width = 6, height = 4
          widget = {
            title = "Air events waiting to be read"
            xyChart = {
              dataSets = [{
                plotType   = "LINE"
                targetAxis = "Y1"
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter      = "resource.type = \"pubsub_subscription\" AND resource.labels.subscription_id = \"${local.subscription}\" AND metric.type = \"pubsub.googleapis.com/subscription/num_undelivered_messages\""
                    aggregation = { alignmentPeriod = "60s", perSeriesAligner = "ALIGN_MAX" }
                  }
                }
              }]
            }
          }
        },
        {
          xPos = 6, width = 6, height = 4
          widget = {
            title = "Age of the oldest unread air event (seconds)"
            xyChart = {
              dataSets = [{
                plotType   = "LINE"
                targetAxis = "Y1"
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter      = "resource.type = \"pubsub_subscription\" AND resource.labels.subscription_id = \"${local.subscription}\" AND metric.type = \"pubsub.googleapis.com/subscription/oldest_unacked_message_age\""
                    aggregation = { alignmentPeriod = "60s", perSeriesAligner = "ALIGN_MAX" }
                  }
                }
              }]
              thresholds = [{ value = var.alert_after_minutes * 60, label = "alert" }]
            }
          }
        },
        {
          yPos = 4, width = 6, height = 4
          widget = {
            title = "Dataflow: how far behind the pipeline is (seconds)"
            xyChart = {
              dataSets = [{
                plotType   = "LINE"
                targetAxis = "Y1"
                timeSeriesQuery = {
                  timeSeriesFilter = {
                    filter      = "resource.type = \"dataflow_job\" AND metric.type = \"dataflow.googleapis.com/job/system_lag\""
                    aggregation = { alignmentPeriod = "60s", perSeriesAligner = "ALIGN_MAX" }
                  }
                }
              }]
            }
          }
        },
        {
          xPos = 6, yPos = 4, width = 6, height = 4
          widget = {
            title = "Alerts"
            alertChart = {
              name = google_monitoring_alert_policy.air_backlog.name
            }
          }
        },
      ]
    }
  })
}

# ------------------------------------------------------------------ budget

# A budget doesn't stop anything: it emails you as spending passes each line.
resource "google_billing_budget" "platform" {
  billing_account = var.billing_account
  display_name    = "Freight platform"

  budget_filter {
    projects = ["projects/${data.google_project.this.number}"]

    # Your free-trial credits pay the bill, so with credits counted your spend
    # looks like zero. Leave them out to see what the platform really costs.
    credit_types_treatment = "EXCLUDE_ALL_CREDITS"
  }

  amount {
    specified_amount {
      units = tostring(var.monthly_budget)
    }
  }

  threshold_rules {
    threshold_percent = 0.5
  }
  threshold_rules {
    threshold_percent = 0.9
  }
  # Warns before it happens: on track to pass the budget by the end of the month.
  threshold_rules {
    threshold_percent = 1.0
    spend_basis       = "FORECASTED_SPEND"
  }

  all_updates_rule {
    monitoring_notification_channels = [google_monitoring_notification_channel.email.id]
  }

  depends_on = [google_project_service.services]
}
