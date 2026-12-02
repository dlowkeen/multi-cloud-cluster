# Installs Flux on aws-usw2-lab-01 and points it at gitops/clusters/aws-usw2-lab-01.
# Identity comes from infra/registry/clusters/aws-usw2-lab-01.yaml.
# Bump ref to roll this module forward. Canary first, then ring-1.

terraform {
  backend "s3" {
    bucket = "<state-bucket>"
    key    = "clusters/aws-usw2-lab-01/flux.tfstate"
    region = "<state-bucket-region>"
  }
}

module "flux" {
  source = "git::https://github.com/<you>/multicloud-lab.git//infra/modules/platform/flux-bootstrap?ref=v0.1.0"
}
