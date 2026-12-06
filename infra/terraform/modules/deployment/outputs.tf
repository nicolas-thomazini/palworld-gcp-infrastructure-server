output "bucket_name" {
  description = "Deployment artifacts bucket."
  value       = google_storage_bucket.deployments.name
}

output "secret_id" {
  description = "Secret containing Palworld environment configuration."
  value       = google_secret_manager_secret.server_env.secret_id
}
