output "network_name" {
  description = "VPC name."
  value       = module.network.network_name
}

output "subnet_name" {
  description = "Subnet name."
  value       = module.network.subnet_name
}

output "pod_range_name" {
  description = "Secondary range for pods."
  value       = module.network.pod_range_name
}

output "service_range_name" {
  description = "Secondary range for services."
  value       = module.network.service_range_name
}

output "nat_name" {
  description = "Cloud NAT name. Removed on destroy."
  value       = module.network.nat_name
}
