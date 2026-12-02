# VPC for aws-usw2-lab. CIDR and region come from
# infra/registry/networks/aws-usw2-lab.yaml.
# Bump ref to roll this module forward.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "networks/aws-usw2-lab.tfstate"
    region = "<state-bucket-region>"
  }
}

module "network" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/network/aws?ref=v0.1.0"
}
