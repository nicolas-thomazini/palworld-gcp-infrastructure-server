variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "bucket_name" {
  description = "Globally unique deployment bucket name."
  type        = string
}

variable "location" {
  description = "Deployment bucket location."
  type        = string
}

variable "service_account_email" {
  description = "VM service account email."
  type        = string
}

variable "environment" {
  description = "Deployment environment."
  type        = string
}
