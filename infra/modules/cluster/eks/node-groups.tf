data "aws_eks_node_groups" "existing" {
  count = local.cluster_already_exists ? 1 : 0

  cluster_name = var.cluster_name
}

locals {
  existing_node_group_names = toset(flatten([
    for group in data.aws_eks_node_groups.existing : group.names
  ]))
}

data "aws_eks_node_group" "existing" {
  for_each = setintersection(toset(keys(var.node_groups)), local.existing_node_group_names)

  cluster_name    = var.cluster_name
  node_group_name = each.value
}

resource "aws_eks_node_group" "this" {
  for_each = var.node_groups

  cluster_name         = aws_eks_cluster.this.name
  node_group_name      = each.key
  node_role_arn        = aws_iam_role.node.arn
  subnet_ids           = each.value.subnet_ids != null ? each.value.subnet_ids : var.subnet_ids
  version              = each.value.kubernetes_version
  ami_type             = each.value.launch_template == null ? each.value.ami_type : null
  capacity_type        = each.value.capacity_type
  disk_size            = each.value.launch_template == null ? each.value.disk_size : null
  instance_types       = each.value.launch_template == null ? each.value.instance_types : null
  labels               = each.value.labels
  force_update_version = each.value.force_update_version

  scaling_config {
    min_size     = each.value.min_size
    max_size     = each.value.max_size
    desired_size = each.value.desired_size
  }

  update_config {
    max_unavailable            = each.value.max_unavailable_percentage == null ? coalesce(each.value.max_unavailable, 1) : null
    max_unavailable_percentage = each.value.max_unavailable_percentage
  }

  dynamic "launch_template" {
    for_each = each.value.launch_template == null ? [] : [each.value.launch_template]

    content {
      id      = launch_template.value.id
      name    = launch_template.value.name
      version = launch_template.value.version
    }
  }

  dynamic "taint" {
    for_each = each.value.taints

    content {
      key    = taint.value.key
      value  = taint.value.value
      effect = taint.value.effect
    }
  }

  tags = local.tags

  lifecycle {
    precondition {
      condition     = each.value.min_size >= 0 && each.value.min_size <= each.value.max_size && each.value.desired_size >= each.value.min_size && each.value.desired_size <= each.value.max_size
      error_message = "Node group ${each.key} must satisfy 0 <= min_size <= desired_size <= max_size."
    }

    precondition {
      condition = (
        (each.value.max_unavailable == null && each.value.max_unavailable_percentage == null) ||
        (each.value.max_unavailable != null && each.value.max_unavailable_percentage == null) ||
        (each.value.max_unavailable == null && each.value.max_unavailable_percentage != null)
      )
      error_message = "Node group ${each.key} must set only one of max_unavailable or max_unavailable_percentage."
    }

    precondition {
      condition     = each.value.launch_template == null || ((each.value.launch_template.id != null) != (each.value.launch_template.name != null))
      error_message = "Node group ${each.key} launch_template must set exactly one of id or name."
    }

    precondition {
      condition     = each.value.launch_template != null || each.value.disk_size >= 20
      error_message = "Node group ${each.key} disk_size must be at least 20 GiB when no launch template is set."
    }

    precondition {
      condition     = tonumber(split(".", each.value.kubernetes_version)[1]) <= tonumber(split(".", var.cluster_version)[1]) && split(".", each.value.kubernetes_version)[0] == split(".", var.cluster_version)[0]
      error_message = "Node group ${each.key} Kubernetes version ${each.value.kubernetes_version} is ahead of the control plane ${var.cluster_version}. Upgrade the control plane first."
    }

    precondition {
      condition     = tonumber(split(".", var.cluster_version)[1]) - tonumber(split(".", each.value.kubernetes_version)[1]) <= 3
      error_message = "Node group ${each.key} version ${each.value.kubernetes_version} is more than three minors behind control plane ${var.cluster_version}."
    }

    precondition {
      condition     = contains(local.existing_node_group_names, each.key) || each.value.kubernetes_version == var.cluster_version
      error_message = "New node group ${each.key} must be created at the control plane version ${var.cluster_version}."
    }

    precondition {
      condition = !contains(local.existing_node_group_names, each.key) ? true : (
        var.allow_kubernetes_downgrade ||
        tonumber(split(".", each.value.kubernetes_version)[1]) >= tonumber(split(".", data.aws_eks_node_group.existing[each.key].version)[1])
      )
      error_message = "Refusing to downgrade node group ${each.key} from ${try(data.aws_eks_node_group.existing[each.key].version, "unknown")} to ${each.value.kubernetes_version}."
    }

    precondition {
      condition = !contains(local.existing_node_group_names, each.key) ? true : (
        var.allow_kubernetes_downgrade ||
        tonumber(split(".", each.value.kubernetes_version)[1]) - tonumber(split(".", data.aws_eks_node_group.existing[each.key].version)[1]) <= 1
      )
      error_message = "Node group ${each.key} must move at most one minor version per apply."
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.node,
    aws_eks_addon.before_compute,
  ]
}
