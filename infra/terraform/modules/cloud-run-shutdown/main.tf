resource "google_project_service" "required_apis" {
  for_each = toset([
    "run.googleapis.com",
    "artifactregistry.googleapis.com",
    "iap.googleapis.com",
  ])

  project            = var.project_id
  service            = each.value
  disable_on_destroy = false
}

resource "google_service_account" "shutdown" {
  project      = var.project_id
  account_id   = "palworld-shutdown"
  display_name = "Palworld Shutdown Orchestrator"
  description  = "Runs the controlled Palworld shutdown and backup workflow."
}

resource "google_artifact_registry_repository" "shutdown" {
  project       = var.project_id
  location      = var.region
  repository_id = "palworld-shutdown"
  description   = "Container images for the Palworld shutdown Cloud Run Job."
  format        = "DOCKER"

  depends_on = [
    google_project_service.required_apis,
  ]

  labels = {
    application = "palworld"
    environment = var.environment
    managed_by  = "terraform"
  }
}

resource "google_compute_instance_iam_member" "shutdown_os_login" {
  project       = var.project_id
  zone          = var.zone
  instance_name = var.instance_name
  role          = "roles/compute.osLogin"
  member        = "serviceAccount:${google_service_account.shutdown.email}"
}

resource "google_iap_tunnel_instance_iam_member" "shutdown_iap" {
  project  = var.project_id
  zone     = var.zone
  instance = var.instance_name

  role   = "roles/iap.tunnelResourceAccessor"
  member = "serviceAccount:${google_service_account.shutdown.email}"

  depends_on = [
    google_project_service.required_apis,
  ]
}

resource "google_service_account_iam_member" "shutdown_vm_service_account_user" {
  service_account_id = "projects/${var.project_id}/serviceAccounts/${var.vm_service_account_email}"
  role               = "roles/iam.serviceAccountUser"
  member             = "serviceAccount:${google_service_account.shutdown.email}"
}

resource "google_project_iam_custom_role" "shutdown_vm_operator" {
  project     = var.project_id
  role_id     = "palworldShutdownVmOperator"
  title       = "Palworld Shutdown VM Operator"
  description = "Allows reading and stopping the Palworld VM."
  stage       = "GA"

  permissions = [
    "compute.instances.get",
    "compute.instances.stop",
  ]
}

resource "google_compute_instance_iam_member" "shutdown_vm_operator" {
  project       = var.project_id
  zone          = var.zone
  instance_name = var.instance_name
  role          = google_project_iam_custom_role.shutdown_vm_operator.name
  member        = "serviceAccount:${google_service_account.shutdown.email}"
}

resource "google_project_iam_custom_role" "shutdown_project_reader" {
  project     = var.project_id
  role_id     = "palworldShutdownProjectReader"
  title       = "Palworld Shutdown Project Reader"
  description = "Allows reading project metadata and zonal operations."
  stage       = "GA"

  permissions = [
    "compute.projects.get",
    "compute.zoneOperations.get",
  ]
}

resource "google_project_iam_member" "shutdown_project_reader" {
  project = var.project_id
  role    = google_project_iam_custom_role.shutdown_project_reader.name
  member  = "serviceAccount:${google_service_account.shutdown.email}"
}


resource "google_cloud_run_v2_job" "shutdown" {
  project             = var.project_id
  name                = var.job_name
  location            = var.region
  deletion_protection = false

  template {
    task_count  = 1
    parallelism = 1

    template {
      service_account = google_service_account.shutdown.email
      timeout         = "8400s"
      max_retries     = 0

      containers {
        image = var.container_image

        env {
          name  = "GCP_PROJECT_ID"
          value = var.project_id
        }

        env {
          name  = "GCP_ZONE"
          value = var.zone
        }

        env {
          name  = "VM_INSTANCE_NAME"
          value = var.instance_name
        }

        resources {
          limits = {
            cpu    = "1"
            memory = "1Gi"
          }
        }
      }
    }
  }

  depends_on = [
    google_project_service.required_apis,
    google_project_iam_member.shutdown_project_reader,
    google_compute_instance_iam_member.shutdown_vm_operator,
    google_compute_instance_iam_member.shutdown_os_login,
    google_iap_tunnel_instance_iam_member.shutdown_iap,
    google_service_account_iam_member.shutdown_vm_service_account_user,
  ]
}

