resource "aws_cloudwatch_log_group" "cluster" {
  count = length(var.enabled_cluster_log_types) > 0 ? 1 : 0

  name              = "/aws/eks/${var.cluster_name}/cluster"
  retention_in_days = var.cluster_log_retention_in_days
  tags              = local.tags
}

resource "aws_eks_cluster" "this" {
  name     = var.cluster_name
  version  = var.cluster_version
  role_arn = aws_iam_role.cluster.arn

  # Add-ons are created explicitly in addons.tf. Changing this forces a new cluster.
  bootstrap_self_managed_addons = false
  deletion_protection           = var.deletion_protection
  enabled_cluster_log_types     = var.enabled_cluster_log_types
  force_update_version          = var.force_update_version

  access_config {
    authentication_mode                         = var.authentication_mode
    bootstrap_cluster_creator_admin_permissions = var.bootstrap_cluster_creator_admin_permissions
  }

  vpc_config {
    subnet_ids              = var.subnet_ids
    endpoint_private_access = var.endpoint_private_access
    endpoint_public_access  = var.endpoint_public_access
    public_access_cidrs     = var.endpoint_public_access ? var.endpoint_public_access_cidrs : null
    security_group_ids      = var.additional_security_group_ids
  }

  encryption_config {
    resources = ["secrets"]

    provider {
      key_arn = local.kms_key_arn
    }
  }

  upgrade_policy {
    support_type = var.upgrade_support_type
  }

  dynamic "kubernetes_network_config" {
    for_each = var.service_ipv4_cidr == null ? [] : [var.service_ipv4_cidr]

    content {
      service_ipv4_cidr = kubernetes_network_config.value
    }
  }

  tags = local.tags

  # The API does not return bootstrap_cluster_creator_admin_permissions, so a
  # plan would otherwise try to clear it after create.
  lifecycle {
    ignore_changes = [
      access_config[0].bootstrap_cluster_creator_admin_permissions,
    ]

    precondition {
      condition     = alltrue([for subnet in data.aws_subnet.selected : subnet.vpc_id == var.vpc_id])
      error_message = "Every subnet in subnet_ids and node group subnet_ids must belong to vpc_id ${var.vpc_id}."
    }

    precondition {
      condition = (
        var.allow_kubernetes_downgrade ||
        local.current_version_number == null ||
        local.requested_version_number >= local.current_version_number
      )
      error_message = "Refusing to downgrade ${var.cluster_name} from ${local.current_version_raw} to ${var.cluster_version}. EKS does not support control plane downgrades."
    }

    precondition {
      condition = (
        var.allow_kubernetes_downgrade ||
        local.current_version_number == null ||
        local.requested_version_number - local.current_version_number <= 1
      )
      error_message = "EKS requires sequential minor upgrades. ${var.cluster_name} is ${local.current_version_raw}; ${var.cluster_version} skips a minor version. Upgrade one minor version per apply."
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.cluster,
    aws_iam_role_policy_attachment.cluster_vpc_resource_controller,
    aws_iam_role_policy.cluster_kms,
    aws_cloudwatch_log_group.cluster,
  ]
}
