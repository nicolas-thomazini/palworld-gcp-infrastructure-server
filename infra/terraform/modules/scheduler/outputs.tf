output "service_account_email" {
  description = "Service account used by Cloud Scheduler."
  value       = google_service_account.scheduler.email
}

output "job_names" {
  description = "Cloud Scheduler job names."
  value       = [for job in google_cloud_scheduler_job.vm_power : job.name]
}

output "scheduler_region" {
  description = "Region hosting Cloud Scheduler jobs."
  value       = var.scheduler_region
}
