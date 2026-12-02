data "aws_eks_addon_version" "this" {
  for_each = toset(["vpc-cni", "coredns", "kube-proxy", "aws-ebs-csi-driver"])

  addon_name         = each.value
  kubernetes_version = var.addon_kubernetes_version
}

module "eks" {
  source = "../.."

  cluster_name    = var.cluster_name
  cluster_version = var.cluster_version
  vpc_id          = var.vpc_id
  subnet_ids      = var.subnet_ids

  endpoint_public_access       = var.endpoint_public_access
  endpoint_public_access_cidrs = var.endpoint_public_access_cidrs

  node_groups = {
    system = {
      kubernetes_version = var.node_kubernetes_version
      instance_types     = ["m6i.large"]
      capacity_type      = "ON_DEMAND"
      ami_type           = "AL2023_x86_64_STANDARD"
      disk_size          = 20
      min_size           = 2
      max_size           = 3
      desired_size       = 2
      max_unavailable    = 1
      labels = {
        workload = "system"
      }
    }

    application = {
      kubernetes_version = var.node_kubernetes_version
      instance_types     = ["m6i.large", "m6i.xlarge"]
      capacity_type      = "SPOT"
      ami_type           = "AL2023_x86_64_STANDARD"
      disk_size          = 50
      min_size           = 1
      max_size           = 6
      desired_size       = 2
      max_unavailable    = 1
      labels = {
        workload = "application"
      }
    }
  }

  addons = {
    for name, addon in data.aws_eks_addon_version.this : name => {
      version = addon.version
    }
  }

  tags = var.tags
}
