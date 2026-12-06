resource "google_project_service" "cloud_scheduler" {
  project            = var.project_id
  service            = "cloudscheduler.googleapis.com"
  disable_on_destroy = false
}

resource "google_service_account" "scheduler" {
  project      = var.project_id
  account_id   = "palworld-scheduler"
  display_name = "Palworld VM Scheduler"
  description  = "Starts and stops only the Palworld VM."
}

resource "google_project_iam_custom_role" "vm_power" {
  project     = var.project_id
  role_id     = "palworldVmPower"
  title       = "Palworld VM Power Control"
  description = "Allows starting and stopping the Palworld VM."
  stage       = "GA"

  permissions = [
    "compute.instances.start",
    "compute.instances.stop",
  ]
}

resource "google_compute_instance_iam_member" "scheduler_vm_power" {
  project       = var.project_id
  zone          = var.zone
  instance_name = var.instance_name
  role          = google_project_iam_custom_role.vm_power.name
  member        = "serviceAccount:${google_service_account.scheduler.email}"
}

resource "google_service_account_iam_member" "admin_act_as_scheduler" {
  service_account_id = google_service_account.scheduler.name
  role               = "roles/iam.serviceAccountUser"
  member             = "user:${var.admin_user_email}"
}

locals {
  jobs = {
    start_weekdays = {
      name        = "palworld-start-weekdays"
      description = "Starts Palworld from Monday to Thursday."
      schedule    = "0 22 * * 1-4"
      action      = "start"
    }

    start_weekend = {
      name        = "palworld-start-weekend"
      description = "Starts Palworld from Friday to Sunday."
      schedule    = "0 20 * * 0,5,6"
      action      = "start"
    }

    stop_weekdays = {
      name        = "palworld-stop-weekdays"
      description = "Stops the Palworld VM from Tuesday to Friday."
      schedule    = "5 1 * * 1-5"
      action      = "stop"
    }

    stop_weekend = {
      name        = "palworld-stop-weekend"
      description = "Stops the Palworld VM from Saturday to Monday."
      schedule    = "5 4 * * 0,6"
      action      = "stop"
    }
  }
}

resource "google_cloud_scheduler_job" "vm_power" {
  for_each = local.jobs

  project          = var.project_id
  region           = var.scheduler_region
  name             = each.value.name
  description      = each.value.description
  schedule         = each.value.schedule
  time_zone        = var.time_zone
  attempt_deadline = "320s"

  http_target {
    http_method = "POST"

    uri = "https://compute.googleapis.com/compute/v1/projects/${var.project_id}/zones/${var.zone}/instances/${var.instance_name}/${each.value.action}"

    oauth_token {
      service_account_email = google_service_account.scheduler.email
      scope                 = "https://www.googleapis.com/auth/cloud-platform"
    }
  }

  depends_on = [
    google_project_service.cloud_scheduler,
    google_compute_instance_iam_member.scheduler_vm_power,
    google_service_account_iam_member.admin_act_as_scheduler,
  ]
}

