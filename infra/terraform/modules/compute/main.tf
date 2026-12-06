resource "google_compute_address" "public_ip" {
  project      = var.project_id
  name         = "${var.instance_name}-ip"
  region       = var.region
  address_type = "EXTERNAL"
  network_tier = "PREMIUM"
}

resource "google_compute_disk" "game_data" {
  project = var.project_id
  name    = "${var.instance_name}-data"
  zone    = var.zone
  type    = "pd-balanced"
  size    = var.data_disk_size_gb

  lifecycle {
    prevent_destroy = true
  }
}

resource "google_compute_instance" "server" {
  project             = var.project_id
  name                = var.instance_name
  zone                = var.zone
  machine_type        = var.machine_type
  tags                = ["palworld-server"]
  deletion_protection = true

  allow_stopping_for_update = true

  boot_disk {
    initialize_params {
      image = var.boot_image
      size  = var.boot_disk_size_gb
      type  = "pd-balanced"
    }

    auto_delete = true
  }

  attached_disk {
    source      = google_compute_disk.game_data.self_link
    device_name = "palworld-data"
    mode        = "READ_WRITE"
  }

  network_interface {
    subnetwork = var.subnetwork

    access_config {
      nat_ip = google_compute_address.public_ip.address
    }
  }

  service_account {
    email  = var.service_account
    scopes = ["cloud-platform"]
  }

  metadata = {
    enable-oslogin             = "TRUE"
    block-project-ssh-keys     = "TRUE"
    palworld-project-id        = var.project_id
    palworld-deployment-bucket = var.deployment_bucket
    palworld-deployment-object = var.deployment_object
    palworld-secret-id         = var.secret_id
    palworld-backup-bucket     = var.backup_bucket
  }

  metadata_startup_script = file(
    "${path.module}/scripts/startup-script.sh"
  )

  labels = {
    application = "palworld"
    environment = "production"
    managed_by  = "terraform"
  }
}

