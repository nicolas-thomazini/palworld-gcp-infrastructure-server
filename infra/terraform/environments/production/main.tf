module "network" {
  source = "../../modules/network"

  project_id   = var.project_id
  region       = var.region
  network_name = var.network_name
  subnet_name  = var.subnet_name
  subnet_cidr  = var.subnet_cidr
}

module "security" {
  source = "../../modules/security"

  project_id        = var.project_id
  network_self_link = module.network.network_self_link
  admin_user_email  = var.admin_user_email
}

module "compute" {
  source = "../../modules/compute"

  project_id        = var.project_id
  zone              = var.zone
  region            = var.region
  instance_name     = var.instance_name
  machine_type      = var.machine_type
  boot_disk_size_gb = var.boot_disk_size_gb
  data_disk_size_gb = var.data_disk_size_gb
  boot_image        = var.boot_image
  subnetwork        = module.network.subnetwork_self_link
  service_account   = module.security.service_account_email

  depends_on = [module.security]
}

module "storage" {
  source = "../../modules/storage"

  project_id            = var.project_id
  bucket_name           = var.backup_bucket_name
  location              = var.region
  retention_days        = var.backup_retention_days
  service_account_email = module.security.service_account_email
  environment           = var.environment
}

