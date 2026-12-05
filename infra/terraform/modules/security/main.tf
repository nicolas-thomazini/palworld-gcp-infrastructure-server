resource "google_service_account" "palworld" {
  project      = var.project_id
  account_id   = "palworld-server"
  display_name = "Palworld Dedicated Server"
  description  = "Service account used by the Palworld Compute Engine VM."
}

resource "google_compute_firewall" "allow_iap_ssh" {
  project       = var.project_id
  name          = "palworld-allow-iap-ssh"
  network       = var.network_self_link
  direction     = "INGRESS"
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["palworld-server"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

resource "google_compute_firewall" "allow_palworld_game" {
  project       = var.project_id
  name          = "palworld-allow-game"
  network       = var.network_self_link
  direction     = "INGRESS"
  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["palworld-server"]

  allow {
    protocol = "udp"
    ports    = ["8211"]
  }
}

resource "google_project_iam_member" "admin_iap_tunnel" {
  project = var.project_id
  role    = "roles/iap.tunnelResourceAccessor"
  member  = "user:${var.admin_user_email}"
}

resource "google_project_iam_member" "admin_os_login" {
  project = var.project_id
  role    = "roles/compute.osAdminLogin"
  member  = "user:${var.admin_user_email}"
}

resource "google_service_account_iam_member" "admin_service_account_user" {
  service_account_id = google_service_account.palworld.name
  role               = "roles/iam.serviceAccountUser"
  member             = "user:${var.admin_user_email}"
}

