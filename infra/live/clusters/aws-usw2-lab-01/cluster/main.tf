# EKS cluster for aws-usw2-lab-01. Identity and sizing come from
# infra/registry/clusters/aws-usw2-lab-01.yaml.
# The backend uses the tooling role. The provider assumes terraform-apply
# in this cluster's account. Bump ref to roll this module forward. Canary first, then ring-1.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "clusters/aws-usw2-lab-01/cluster.tfstate"
    region = "<state-bucket-region>"
  }
}

variable "account_id" {
  type        = string
  description = "From infra/registry/clusters/aws-usw2-lab-01.yaml. Must match network aws-usw2-lab."
}

provider "aws" {
  region = "us-west-2"

  assume_role {
    role_arn = "arn:aws:iam::${var.account_id}:role/terraform-apply"
  }
}

module "cluster" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/cluster/eks?ref=v0.1.0"
}
