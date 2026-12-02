# DNS zone, weighted records, and health checks in front of both clusters.
# Lives in the tooling account: one record set points at every cluster.
# Apply after each cluster's ingress has a load balancer hostname.
# The Cloudflare token for phase 2 is the one static GitHub secret.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "edge/edge.tfstate"
    region = "<state-bucket-region>"
  }
}

variable "tooling_account_id" {
  type        = string
  description = "Tooling account. terraform-apply there hosts the shared DNS records."
}

provider "aws" {
  region = "<state-bucket-region>"

  assume_role {
    role_arn = "arn:aws:iam::${var.tooling_account_id}:role/terraform-apply"
  }
}

module "dns" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/edge/dns-weighted?ref=v0.1.0"
}
