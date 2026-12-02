# GKE cluster for gcp-usc1-lab-01. Identity and sizing come from
# infra/registry/clusters/gcp-usc1-lab-01.yaml.
# Bump ref to roll this module forward.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "clusters/gcp-usc1-lab-01/cluster.tfstate"
    region = "<state-bucket-region>"
  }
}

module "cluster" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/cluster/gke?ref=v0.1.0"
}
