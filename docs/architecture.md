# Palworld Infrastructure Architecture

## Current target

- GCP project: `palworld-cloud-2026`
- Region: `southamerica-west1` (Santiago, Chile)
- Zone: `southamerica-west1-a`
- VM: `e2-standard-4` (4 vCPUs, 16 GB RAM)
- OS: Ubuntu Server 24.04 LTS
- Boot disk: 30 GB, balanced persistent disk
- Game data disk: 50 GB, balanced persistent disk
- Network: dedicated VPC and subnet
- Public IP: reserved regional external IPv4
- IaC: Terraform

## Network security

- SSH is restricted to Google IAP TCP forwarding source range.
- Palworld game traffic uses UDP port 8211.
- Administrative REST API is not exposed publicly.
- VM uses a dedicated service account.

## Operations

The VM is intended to run only during scheduled gaming windows.
Automated start/stop and graceful shutdown will be implemented in later phases.

## Cost notes

Compute Engine VM and persistent disks have different billing behavior.
Stopping the VM does not delete persistent disks or release a reserved static IP.
Actual cost must be checked in Google Cloud Pricing Calculator and Billing reports.

## Deployment status

Terraform configuration is being implemented.
No production resources should be created until `terraform plan` is reviewed.