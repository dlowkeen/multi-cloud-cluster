# DNS zone, weighted records, and health checks in front of both clusters.
# Apply after each cluster's ingress has a load balancer hostname.
# Bump ref to roll this module forward.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "edge/edge.tfstate"
    region = "<state-bucket-region>"
  }
}

module "dns" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/edge/dns-weighted?ref=v0.1.0"
}
