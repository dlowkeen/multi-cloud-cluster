output "cluster_name" {
  description = "EKS cluster name."
  value       = module.eks.cluster_name
}

output "cluster_endpoint" {
  description = "API server endpoint."
  value       = module.eks.cluster_endpoint
}

output "cluster_oidc_issuer_url" {
  description = "OIDC issuer URL."
  value       = module.eks.cluster_oidc_issuer_url
}

output "node_groups" {
  description = "Managed node group names and ARNs."
  value       = module.eks.node_groups
}

output "addons" {
  description = "Managed add-on names and versions."
  value       = module.eks.addons
}
