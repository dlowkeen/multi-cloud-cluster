variable "name" {
  type        = string
  description = "Network name, such as aws-usw2-lab. Used on every Name tag."

  validation {
    condition     = can(regex("^[0-9A-Za-z][A-Za-z0-9-]*$", var.name)) && length(var.name) <= 32
    error_message = "name must start with a letter or digit, contain only letters, digits, and hyphens, and be at most 32 characters."
  }
}

variable "cidr" {
  type        = string
  description = "VPC CIDR, such as 10.10.0.0/16. Public /24s are carved from the start and private /20s follow, unless subnet CIDRs are set explicitly."

  validation {
    condition     = can(cidrhost(var.cidr, 0)) && tonumber(split("/", var.cidr)[1]) <= 20
    error_message = "cidr must be an IPv4 CIDR of prefix /20 or larger (a smaller prefix number)."
  }
}

variable "az_count" {
  type        = number
  description = "Availability zones to use. EKS needs at least two. Each zone gets one public and one private subnet."
  default     = 2

  validation {
    condition     = var.az_count >= 2 && var.az_count <= 3
    error_message = "az_count must be 2 or 3."
  }
}

variable "public_subnet_cidrs" {
  type        = list(string)
  description = "Public subnet CIDRs, one per AZ, inside cidr. Null carves them from cidr. These subnets hold the NAT gateway. They do not launch instances with public IPv4 addresses."
  default     = null
}

variable "private_subnet_cidrs" {
  type        = list(string)
  description = "Private subnet CIDRs, one per AZ, inside cidr. Null carves them from cidr. Pass the resulting subnet IDs to the EKS module."
  default     = null
}

variable "single_nat_gateway" {
  type        = bool
  description = "One NAT gateway shared by every private subnet. This is the hourly charge: about $0.045 per hour in us-west-2, plus $0.005 per hour for its public IPv4, billed from the moment apply finishes until destroy. Set false for one NAT per AZ, which multiplies that charge."
  default     = true
}

variable "enable_s3_endpoint" {
  type        = bool
  description = "Gateway VPC endpoint for S3. Free, and it keeps S3 traffic off the NAT gateway."
  default     = true
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to every resource."
  default     = {}
}
