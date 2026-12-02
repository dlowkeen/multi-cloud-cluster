# Installs Flux on aws-usw2-lab-01 and points it at gitops/clusters/aws-usw2-lab-01.
# Identity comes from infra/registry/clusters/aws-usw2-lab-01.yaml.
# Same account hop as the cluster stack. Bump ref to roll this module forward.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "clusters/aws-usw2-lab-01/flux.tfstate"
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

module "flux" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/platform/flux-bootstrap?ref=v0.1.0"
}
