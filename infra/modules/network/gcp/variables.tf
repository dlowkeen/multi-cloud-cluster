variable "name" {
  type        = string
  description = "VPC and subnet name, such as gcp-usc1-lab."

  validation {
    condition     = can(regex("^[a-z](?:[-a-z0-9]{0,30}[a-z0-9])?$", var.name))
    error_message = "name must be a lowercase DNS label of at most 32 characters."
  }
}

variable "region" {
  type        = string
  description = "Region for the subnet, Cloud Router, and Cloud NAT, such as us-central1."
}

variable "cidr" {
  type        = string
  description = "Address plan for this network, such as 10.20.0.0/16. The subnet, pod range, and service range are carved from it unless those CIDRs are set explicitly."

  validation {
    condition     = can(cidrhost(var.cidr, 0)) && tonumber(split("/", var.cidr)[1]) <= 16
    error_message = "cidr must be an IPv4 CIDR of prefix /16 or larger (a smaller prefix number)."
  }
}

variable "node_cidr" {
  type        = string
  description = "Primary subnet CIDR for nodes. Null uses the first /20 of cidr."
  default     = null
}

variable "pod_cidr" {
  type        = string
  description = "Secondary range for GKE pods. Null uses the second /20 of cidr, which holds about 16 nodes at the default 110 pods per node."
  default     = null
}

variable "service_cidr" {
  type        = string
  description = "Secondary range for GKE services. Null uses a /24 after the pod range."
  default     = null
}

variable "enable_cloud_nat" {
  type        = bool
  description = "Cloud NAT for nodes without public IPs. The gateway fee is $0.0014 per hour for each VM using it, plus $0.005 per hour for the external IP it allocates. Destroying this module deletes the gateway and releases that IP. Private GKE nodes cannot pull images without it."
  default     = true
}
