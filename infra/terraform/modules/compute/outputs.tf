output "instance_name" {
  value = google_compute_instance.server.name
}

output "external_ip" {
  value = google_compute_address.public_ip.address
}

output "data_disk_name" {
  value = google_compute_disk.game_data.name
}
