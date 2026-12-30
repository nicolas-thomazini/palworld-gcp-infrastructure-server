output "service_account_email" {
  description = "Email of the Cloud Run shutdown service account."
  value       = google_service_account.shutdown.email
}
