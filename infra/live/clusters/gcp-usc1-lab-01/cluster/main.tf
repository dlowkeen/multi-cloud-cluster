# GKE cluster for gcp-usc1-lab-01. Identity and sizing come from
# infra/registry/clusters/gcp-usc1-lab-01.yaml.
# The S3 backend uses the AWS tooling role. The Google provider impersonates
# terraform-apply in this cluster's project. Bump ref to roll this module forward.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "clusters/gcp-usc1-lab-01/cluster.tfstate"
    region = "<state-bucket-region>"
  }
}

variable "project_id" {
  type        = string
  description = "From infra/registry/clusters/gcp-usc1-lab-01.yaml. Must match network gcp-usc1-lab."
}

provider "google" {
  project = var.project_id
  region  = "us-central1"

  impersonate_service_account = "terraform-apply@${var.project_id}.iam.gserviceaccount.com"
}

module "cluster" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/cluster/gke?ref=v0.1.0"
}
