# VPC for aws-usw2-lab. CIDR, region, and account_id come from
# infra/registry/networks/aws-usw2-lab.yaml.
# The backend uses the tooling role. The provider assumes terraform-apply
# in this network's account. Bump ref to roll this module forward.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "networks/aws-usw2-lab.tfstate"
    region = "<state-bucket-region>"
  }
}

variable "account_id" {
  type        = string
  description = "From infra/registry/networks/aws-usw2-lab.yaml. terraform-apply in this account must trust the tooling role."
}

provider "aws" {
  region = "us-west-2"

  assume_role {
    role_arn = "arn:aws:iam::${var.account_id}:role/terraform-apply"
  }
}

module "network" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/network/aws?ref=v0.1.0"
}
