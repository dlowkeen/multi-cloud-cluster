region          = "us-west-2"
cluster_name    = "aws-usw2-lab-01"
cluster_version = "1.37"

# On first create these must equal cluster_version. During an upgrade, move
# cluster_version first and leave the other two behind. See
# examples/staged-upgrade/README.md.
node_kubernetes_version  = "1.37"
addon_kubernetes_version = "1.37"

vpc_id     = "<vpc-id>"
subnet_ids = ["<private-subnet-a>", "<private-subnet-b>"]

endpoint_public_access       = true
endpoint_public_access_cidrs = ["<your-ip>/32"]

tags = {
  env        = "lab"
  managed-by = "terraform"
}
