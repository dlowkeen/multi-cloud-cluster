# VPC for gcp-usc1-lab. CIDR, region, and project_id come from
# infra/registry/networks/gcp-usc1-lab.yaml.
# The S3 backend uses the AWS tooling role. The Google provider impersonates
# terraform-apply in this network's project. Bump ref to roll this module forward.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "networks/gcp-usc1-lab.tfstate"
    region = "<state-bucket-region>"
  }
}

variable "project_id" {
  type        = string
  description = "From infra/registry/networks/gcp-usc1-lab.yaml. terraform-apply in this project must trust the tooling identity."
}

provider "google" {
  project = var.project_id
  region  = "us-central1"

  impersonate_service_account = "terraform-apply@${var.project_id}.iam.gserviceaccount.com"
}

module "network" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/network/gcp?ref=v0.1.0"

  name   = "gcp-usc1-lab"
  region = "us-central1"
  cidr   = "10.20.0.0/16"
}

output "network_name" {
  description = "Pass to infra/live/clusters/gcp-usc1-lab-01/cluster."
  value       = module.network.network_name
}

output "subnet_name" {
  description = "Pass to the GKE module."
  value       = module.network.subnet_name
}

output "pod_range_name" {
  description = "GKE pod secondary range."
  value       = module.network.pod_range_name
}

output "service_range_name" {
  description = "GKE service secondary range."
  value       = module.network.service_range_name
}
