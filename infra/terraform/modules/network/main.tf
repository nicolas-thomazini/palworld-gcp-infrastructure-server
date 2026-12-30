resource "google_compute_network" "vpc" {
  name                    = var.network_name
  project                 = var.project_id
  auto_create_subnetworks = false
  routing_mode            = "REGIONAL"
}

resource "google_compute_subnetwork" "subnet" {
  name                     = var.subnet_name
  project                  = var.project_id
  region                   = var.region
  network                  = google_compute_network.vpc.id
  ip_cidr_range            = var.subnet_cidr
  private_ip_google_access = true
}

resource "google_compute_firewall" "iap_ssh" {
  name        = "allow-iap-ssh-palworld"
  project     = var.project_id
  network     = google_compute_network.vpc.name
  description = "Allows IAP TCP forwarding to the Palworld VM."

  direction     = "INGRESS"
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["palworld-server"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}
