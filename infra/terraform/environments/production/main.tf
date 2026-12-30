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

module "deployment" {
  source = "../../modules/deployment"

  project_id            = var.project_id
  bucket_name           = var.deployment_bucket_name
  location              = var.region
  service_account_email = module.security.service_account_email
  environment           = var.environment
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
  backup_bucket     = var.backup_bucket_name
  subnetwork        = module.network.subnetwork_self_link
  service_account   = module.security.service_account_email

  deployment_bucket = module.deployment.bucket_name
  deployment_object = var.deployment_object
  secret_id         = module.deployment.secret_id

  depends_on = [
    module.security,
    module.deployment,
    module.storage
  ]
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

module "scheduler" {
  source = "../../modules/scheduler"

  project_id       = var.project_id
  scheduler_region = var.scheduler_region
  time_zone        = var.scheduler_time_zone
  zone             = var.zone
  instance_name    = module.compute.instance_name
  admin_user_email = var.admin_user_email

  shutdown_job_name   = "palworld-shutdown"
  shutdown_job_region = var.region

  depends_on = [
    module.compute,
    module.cloud_run_shutdown,
  ]
}

module "cloud_run_shutdown" {
  source = "../../modules/cloud-run-shutdown"

  project_id               = var.project_id
  region                   = var.region
  zone                     = var.zone
  instance_name            = module.compute.instance_name
  vm_service_account_email = module.security.service_account_email
  environment              = var.environment

  job_name = "palworld-shutdown"

  container_image = "${var.region}-docker.pkg.dev/${var.project_id}/palworld-shutdown/shutdown-orchestrator:v1"

  depends_on = [
    module.network,
    module.security,
    module.compute,
  ]
}

