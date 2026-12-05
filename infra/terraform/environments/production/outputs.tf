output "project_id" {
  description = "GCP project ID."
  value       = var.project_id
}

output "region" {
  description = "Deployment region."
  value       = var.region
}

output "zone" {
  description = "Deployment zone."
  value       = var.zone
}

output "instance_name" {
  description = "Palworld VM name."
  value       = module.compute.instance_name
}

output "instance_external_ip" {
  description = "Public IP address of the Palworld VM."
  value       = module.compute.external_ip
}

output "network_name" {
  description = "VPC network name."
  value       = module.network.network_name
}

output "service_account_email" {
  description = "VM service account."
  value       = module.security.service_account_email
}

output "backup_bucket_name" {
  description = "Cloud Storage backup bucket name."
  value       = module.storage.bucket_name
}

output "backup_bucket_url" {
  description = "Cloud Storage backup bucket URL."
  value       = module.storage.bucket_url
}
