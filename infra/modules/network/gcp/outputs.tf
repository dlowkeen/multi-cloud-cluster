output "network_name" {
  description = "VPC name. Pass this to the GKE module."
  value       = google_compute_network.this.name
}

output "network_id" {
  description = "VPC ID."
  value       = google_compute_network.this.id
}

output "subnet_name" {
  description = "Subnet name. Pass this to the GKE module."
  value       = google_compute_subnetwork.this.name
}

output "subnet_id" {
  description = "Subnet ID."
  value       = google_compute_subnetwork.this.id
}

output "region" {
  description = "Subnet region."
  value       = google_compute_subnetwork.this.region
}

output "pod_range_name" {
  description = "Secondary range name for GKE pods."
  value       = local.pod_range_name
}

output "pod_cidr" {
  description = "Secondary range CIDR for GKE pods."
  value       = local.pod_cidr
}

output "service_range_name" {
  description = "Secondary range name for GKE services."
  value       = local.service_range_name
}

output "service_cidr" {
  description = "Secondary range CIDR for GKE services."
  value       = local.service_cidr
}

output "nat_name" {
  description = "Cloud NAT name. Null when enable_cloud_nat is false. Destroying this module deletes it."
  value       = one(google_compute_router_nat.this[*].name)
}
