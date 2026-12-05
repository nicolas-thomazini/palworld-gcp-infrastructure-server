variable "project_id" {
  type = string
}

variable "network_self_link" {
  type = string
}

variable "admin_user_email" {
  description = "Google account authorized to administer the Palworld VM."
  type        = string
}
