variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "region" {
  description = "Region hosting the Cloud Run Job and Artifact Registry."
  type        = string
}

variable "zone" {
  description = "Zone hosting the Palworld Compute Engine VM."
  type        = string
}

variable "instance_name" {
  description = "Palworld Compute Engine VM name."
  type        = string
}

variable "environment" {
  description = "Deployment environment."
  type        = string
  default     = "production"
}

variable "vm_service_account_email" {
  description = "Service account attached to the Palworld VM."
  type        = string
}

variable "job_name" {
  description = "Cloud Run Job name."
  type        = string
  default     = "palworld-shutdown"
}

variable "container_image" {
  description = "Versioned container image URI in Artifact Registry."
  type        = string
}
