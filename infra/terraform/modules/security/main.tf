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

