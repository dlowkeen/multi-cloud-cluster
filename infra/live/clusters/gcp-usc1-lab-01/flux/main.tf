# Installs Flux on gcp-usc1-lab-01 and points it at gitops/clusters/gcp-usc1-lab-01.
# Identity comes from infra/registry/clusters/gcp-usc1-lab-01.yaml.
# Same project hop as the cluster stack. Bump ref to roll this module forward.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "clusters/gcp-usc1-lab-01/flux.tfstate"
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

module "flux" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/platform/flux-bootstrap?ref=v0.1.0"
}
