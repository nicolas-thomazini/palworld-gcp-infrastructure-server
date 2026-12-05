variable "project_id" {
  type = string
}

variable "region" {
  type = string
}

variable "zone" {
  type = string
}

variable "instance_name" {
  type = string
}

variable "machine_type" {
  type = string
}

variable "boot_disk_size_gb" {
  type = number
}

variable "data_disk_size_gb" {
  type = number
}

variable "boot_image" {
  type = string
}

variable "subnetwork" {
  type = string
}

variable "service_account" {
  type = string
}
