locals {
  addon_role_arns = merge(
    { for name, role in aws_iam_role.irsa : name => role.arn },
    { for name, cfg in local.addons : name => cfg.service_account_role_arn if cfg.service_account_role_arn != null },
  )
}

resource "aws_eks_addon" "before_compute" {
  for_each = local.addons_before_compute

  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = each.value
  addon_version               = local.addons[each.value].version
  resolve_conflicts_on_create = local.addons[each.value].resolve_conflicts_on_create
  resolve_conflicts_on_update = local.addons[each.value].resolve_conflicts_on_update
  service_account_role_arn    = lookup(local.addon_role_arns, each.value, null)
  configuration_values        = local.addons[each.value].configuration_values
  tags                        = local.tags

  lifecycle {
    precondition {
      condition     = local.addons[each.value].version != null
      error_message = "Pin add-on ${each.value}. A null version would move with the control plane. Look up a version compatible with Kubernetes ${var.cluster_version}: aws eks describe-addon-versions --kubernetes-version ${var.cluster_version} --addon-name ${each.value} --query 'addons[].addonVersions[].addonVersion'."
    }

    precondition {
      condition     = contains(["NONE", "OVERWRITE"], local.addons[each.value].resolve_conflicts_on_create)
      error_message = "Add-on ${each.value} resolve_conflicts_on_create must be NONE or OVERWRITE."
    }

    precondition {
      condition     = contains(["NONE", "OVERWRITE", "PRESERVE"], local.addons[each.value].resolve_conflicts_on_update)
      error_message = "Add-on ${each.value} resolve_conflicts_on_update must be NONE, OVERWRITE, or PRESERVE."
    }
  }

  depends_on = [
    aws_iam_role_policy_attachment.irsa,
    aws_iam_openid_connect_provider.cluster,
  ]
}

resource "aws_eks_addon" "after_compute" {
  for_each = local.addons_after_compute

  cluster_name                = aws_eks_cluster.this.name
  addon_name                  = each.value
  addon_version               = local.addons[each.value].version
  resolve_conflicts_on_create = local.addons[each.value].resolve_conflicts_on_create
  resolve_conflicts_on_update = local.addons[each.value].resolve_conflicts_on_update
  service_account_role_arn    = lookup(local.addon_role_arns, each.value, null)
  configuration_values        = local.addons[each.value].configuration_values
  tags                        = local.tags

  lifecycle {
    precondition {
      condition     = local.addons[each.value].version != null
      error_message = "Pin add-on ${each.value}. A null version would move with the control plane. Look up a version compatible with Kubernetes ${var.cluster_version}: aws eks describe-addon-versions --kubernetes-version ${var.cluster_version} --addon-name ${each.value} --query 'addons[].addonVersions[].addonVersion'."
    }

    precondition {
      condition     = contains(["NONE", "OVERWRITE"], local.addons[each.value].resolve_conflicts_on_create)
      error_message = "Add-on ${each.value} resolve_conflicts_on_create must be NONE or OVERWRITE."
    }

    precondition {
      condition     = contains(["NONE", "OVERWRITE", "PRESERVE"], local.addons[each.value].resolve_conflicts_on_update)
      error_message = "Add-on ${each.value} resolve_conflicts_on_update must be NONE, OVERWRITE, or PRESERVE."
    }
  }

  depends_on = [
    aws_eks_node_group.this,
    aws_iam_role_policy_attachment.irsa,
  ]
}
