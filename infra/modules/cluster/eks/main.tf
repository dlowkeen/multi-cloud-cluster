data "aws_caller_identity" "current" {}
data "aws_partition" "current" {}

data "aws_subnet" "selected" {
  for_each = local.all_subnet_ids
  id       = each.value
}

data "aws_eks_clusters" "current" {}

data "aws_eks_cluster" "current" {
  count = local.cluster_already_exists ? 1 : 0
  name  = var.cluster_name
}

locals {
  cluster_already_exists = contains(data.aws_eks_clusters.current.names, var.cluster_name)

  all_subnet_ids = toset(concat(
    var.subnet_ids,
    flatten([
      for group in var.node_groups : group.subnet_ids != null ? group.subnet_ids : []
    ]),
  ))

  requested_version   = split(".", var.cluster_version)
  current_version_raw = one(data.aws_eks_cluster.current[*].version)
  current_version     = local.current_version_raw == null ? null : split(".", local.current_version_raw)

  # major * 1000 + minor. EKS versions are "<major>.<minor>".
  requested_version_number = tonumber(local.requested_version[0]) * 1000 + tonumber(local.requested_version[1])
  current_version_number = local.current_version == null ? null : (
    tonumber(local.current_version[0]) * 1000 + tonumber(local.current_version[1])
  )

  kms_key_arn = try(aws_kms_key.secrets[0].arn, var.kms_key_arn)

  oidc_issuer    = aws_eks_cluster.this.identity[0].oidc[0].issuer
  oidc_host_path = replace(local.oidc_issuer, "https://", "")

  addon_names = toset([
    "vpc-cni",
    "coredns",
    "kube-proxy",
    "aws-ebs-csi-driver",
  ])

  addons_before_compute = toset(["vpc-cni", "kube-proxy"])
  addons_after_compute  = toset(["coredns", "aws-ebs-csi-driver"])

  irsa_service_accounts = {
    "vpc-cni"            = "system:serviceaccount:kube-system:aws-node"
    "aws-ebs-csi-driver" = "system:serviceaccount:kube-system:ebs-csi-controller-sa"
  }

  irsa_policy_arns = {
    "vpc-cni"            = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonEKS_CNI_Policy"
    "aws-ebs-csi-driver" = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AmazonEBSCSIDriverPolicy"
  }

  irsa_addons = {
    for name, subject in local.irsa_service_accounts : name => subject
    if local.addons[name].service_account_role_arn == null
  }

  addons = {
    for name in local.addon_names : name => {
      version                     = try(var.addons[name].version, null)
      resolve_conflicts_on_create = try(var.addons[name].resolve_conflicts_on_create, "OVERWRITE")
      resolve_conflicts_on_update = try(var.addons[name].resolve_conflicts_on_update, "OVERWRITE")
      service_account_role_arn    = try(var.addons[name].service_account_role_arn, null)
      configuration_values        = try(var.addons[name].configuration_values, null)
    }
  }

  tags = merge(var.tags, {
    "eks:cluster-name" = var.cluster_name
  })
}
