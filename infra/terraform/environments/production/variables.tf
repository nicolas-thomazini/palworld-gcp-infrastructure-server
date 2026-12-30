variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "region" {
  description = "Google Cloud region."
  type        = string
  default     = "southamerica-west1"
}

variable "zone" {
  description = "Google Cloud zone."
  type        = string
  default     = "southamerica-west1-a"
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "production"
}

variable "instance_name" {
  description = "Palworld server VM name."
  type        = string
  default     = "palworld-server"
}

variable "machine_type" {
  description = "Compute Engine machine type."
  type        = string
  default     = "e2-standard-4"
}

variable "boot_disk_size_gb" {
  description = "Boot disk size in GB."
  type        = number
  default     = 30
}

variable "data_disk_size_gb" {
  description = "Persistent game data disk size in GB."
  type        = number
  default     = 50
}

variable "boot_image" {
  description = "Ubuntu 24.04 LTS image family."
  type        = string
  default     = "projects/ubuntu-os-cloud/global/images/ubuntu-2404-noble-amd64-v20261222"
}

variable "network_name" {
  description = "VPC network name."
  type        = string
  default     = "palworld-vpc"
}

variable "subnet_name" {
  description = "Subnet name."
  type        = string
  default     = "palworld-subnet"
}

variable "subnet_cidr" {
  description = "Subnet IPv4 range."
  type        = string
  default     = "10.20.0.0/24"
}

variable "admin_user_email" {
  description = "Google account authorized to administer the Palworld VM."
  type        = string
}

variable "backup_bucket_name" {
  description = "Globally unique Cloud Storage bucket name for backups."
  type        = string
}

variable "backup_retention_days" {
  description = "Number of days to retain Palworld backups."
  type        = number
  default     = 30
}

variable "deployment_bucket_name" {
  description = "Globally unique Cloud Storage bucket name for deployment packages."
  type        = string
  default     = "palworld-cloud-2026-deployments"
}

variable "scheduler_region" {
  description = "Cloud Scheduler region."
  type        = string
  default     = "southamerica-east1"
}

variable "scheduler_time_zone" {
  description = "Timezone for VM scheduling."
  type        = string
  default     = "America/Sao_Paulo"
}

variable "deployment_object" {
  description = "Exact Cloud Storage object path for the VM deployment archive."
  type        = string
}
