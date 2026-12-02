# VPC for gcp-usc1-lab. CIDR and region come from
# infra/registry/networks/gcp-usc1-lab.yaml.
# Bump ref to roll this module forward.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "networks/gcp-usc1-lab.tfstate"
    region = "<state-bucket-region>"
  }
}

module "network" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/network/gcp?ref=v0.1.0"
}
