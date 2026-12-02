output "cluster_name" {
  description = "EKS cluster name."
  value       = aws_eks_cluster.this.name
}

output "cluster_arn" {
  description = "EKS cluster ARN."
  value       = aws_eks_cluster.this.arn
}

output "cluster_endpoint" {
  description = "API server endpoint."
  value       = aws_eks_cluster.this.endpoint
}

output "cluster_certificate_authority_data" {
  description = "Base64-encoded certificate authority data for the cluster."
  value       = aws_eks_cluster.this.certificate_authority[0].data
  sensitive   = true
}

output "cluster_security_group_id" {
  description = "Security group EKS created for the cluster."
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}

output "cluster_oidc_issuer_url" {
  description = "OIDC issuer URL for IAM roles for service accounts."
  value       = local.oidc_issuer
}

output "oidc_provider_arn" {
  description = "IAM OIDC provider ARN for the cluster issuer."
  value       = aws_iam_openid_connect_provider.cluster.arn
}

output "cluster_iam_role_arn" {
  description = "IAM role used by the EKS control plane."
  value       = aws_iam_role.cluster.arn
}

output "node_iam_role_arn" {
  description = "IAM role used by the managed node groups."
  value       = aws_iam_role.node.arn
}

output "kms_key_arn" {
  description = "KMS key encrypting Kubernetes secrets."
  value       = local.kms_key_arn
}

output "node_groups" {
  description = "Managed node group names and ARNs, keyed by the name in var.node_groups."
  value = {
    for name, group in aws_eks_node_group.this : name => {
      name = group.node_group_name
      arn  = group.arn
    }
  }
}

output "addons" {
  description = "Managed add-on names and versions."
  value = {
    for name, addon in merge(aws_eks_addon.before_compute, aws_eks_addon.after_compute) : name => {
      name    = addon.addon_name
      version = addon.addon_version
    }
  }
}
