variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "scheduler_region" {
  description = "Cloud Scheduler deployment region."
  type        = string
  default     = "southamerica-east1"
}

variable "zone" {
  description = "Compute Engine VM zone."
  type        = string
}

variable "instance_name" {
  description = "Palworld VM instance name."
  type        = string
}

variable "admin_user_email" {
  description = "Administrator allowed to attach the Scheduler service account."
  type        = string
}

variable "time_zone" {
  description = "Timezone used by Cloud Scheduler jobs."
  type        = string
  default     = "America/Sao_Paulo"
}

variable "shutdown_job_name" {
  description = "Cloud Run Job responsible for graceful Palworld shutdown."
  type        = string
}

variable "shutdown_job_region" {
  description = "Region hosting the Cloud Run shutdown Job."
  type        = string
}
