output "bucket_name" {
  description = "Backup bucket name."
  value       = google_storage_bucket.backups.name
}

output "bucket_url" {
  description = "Backup bucket gs:// URL."
  value       = "gs://${google_storage_bucket.backups.name}"
}

output "bucket_self_link" {
  description = "Backup bucket self link."
  value       = google_storage_bucket.backups.self_link
}
