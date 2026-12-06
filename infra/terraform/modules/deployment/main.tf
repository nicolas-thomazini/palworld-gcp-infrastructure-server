resource "google_project_service" "secret_manager" {
  project            = var.project_id
  service            = "secretmanager.googleapis.com"
  disable_on_destroy = false
}

resource "google_storage_bucket" "deployments" {
  project  = var.project_id
  name     = var.bucket_name
  location = var.location

  storage_class = "STANDARD"

  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"

  versioning {
    enabled = true
  }

  force_destroy = false

  lifecycle {
    prevent_destroy = true
  }

  labels = {
    application = "palworld"
    environment = var.environment
    managed_by  = "terraform"
    purpose     = "deployments"
  }
}

resource "google_storage_bucket_iam_member" "deployment_reader" {
  bucket = google_storage_bucket.deployments.name
  role   = "roles/storage.objectViewer"
  member = "serviceAccount:${var.service_account_email}"
}

resource "google_secret_manager_secret" "server_env" {
  project   = var.project_id
  secret_id = "palworld-server-env"

  replication {
    auto {}
  }

  labels = {
    application = "palworld"
    environment = var.environment
    managed_by  = "terraform"
  }

  depends_on = [
    google_project_service.secret_manager
  ]

  lifecycle {
    prevent_destroy = true
  }
}

resource "google_secret_manager_secret_iam_member" "server_env_accessor" {
  project   = var.project_id
  secret_id = google_secret_manager_secret.server_env.secret_id
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${var.service_account_email}"
}
