variable "project_id" {
  description = "Your GCP project ID"
  type        = string
}

variable "region" {
  description = "Your region"
  type        = string
  default     = "europe-west3"
}

variable "alert_email" {
  description = "Where alerts and budget warnings go"
  type        = string
}

variable "alert_after_minutes" {
  description = "Alert when an air event has waited this long without being read. Set it below your launch customer's freshness target."
  type        = number

  validation {
    condition     = var.alert_after_minutes >= 1
    error_message = "Pub/Sub reports this metric once a minute, so 1 minute is the shortest that works."
  }
}

variable "billing_account" {
  description = "Your billing account ID, like 01A2B3-C4D5E6-F7G8H9"
  type        = string
}

variable "monthly_budget" {
  description = "Your launch customer's monthly budget, from project/shippers.md"
  type        = number
}
