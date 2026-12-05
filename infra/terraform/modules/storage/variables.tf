variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "bucket_name" {
  description = "Globally unique name for the backup bucket."
  type        = string
}

variable "location" {
  description = "Cloud Storage bucket location."
  type        = string
  default     = "southamerica-west1"
}

variable "retention_days" {
  description = "Number of days backup objects must be retained."
  type        = number
  default     = 30

  validation {
    condition     = var.retention_days >= 1
    error_message = "Retention must be at least one day."
  }
}

variable "service_account_email" {
  description = "Service account authorized to access backups."
  type        = string
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "production"
}
