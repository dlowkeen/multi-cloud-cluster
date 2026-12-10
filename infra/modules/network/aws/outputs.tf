output "vpc_id" {
  description = "VPC ID. Pass this to the EKS module."
  value       = aws_vpc.this.id
}

output "vpc_cidr" {
  description = "VPC CIDR."
  value       = aws_vpc.this.cidr_block
}

output "private_subnet_ids" {
  description = "Private subnet IDs, one per availability zone, in zone order. Pass these to the EKS module as subnet_ids."
  value       = [for az in local.azs : aws_subnet.private[az].id]
}

output "public_subnet_ids" {
  description = "Public subnet IDs, one per availability zone. An internet-facing load balancer would use these. This module does not create one."
  value       = [for az in local.azs : aws_subnet.public[az].id]
}

output "nat_gateway_ids" {
  description = "NAT gateway IDs. Destroying this module deletes them and stops the hourly charge."
  value       = [for az in sort(tolist(local.nat_azs)) : aws_nat_gateway.this[az].id]
}

output "availability_zones" {
  description = "Availability zones used for the subnets."
  value       = local.azs
}
