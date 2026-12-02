variable "region" {
  type        = string
  description = "AWS region for the cluster."
}

variable "cluster_name" {
  type        = string
  description = "EKS cluster name."
}

variable "cluster_version" {
  type        = string
  description = "Control plane Kubernetes version."
}

variable "node_kubernetes_version" {
  type        = string
  description = "Kubernetes version for both node groups. Keep this unchanged while upgrading the control plane."
}

variable "addon_kubernetes_version" {
  type        = string
  description = "Kubernetes version used to select add-on versions. Keep this unchanged until the add-on upgrade apply."
}

variable "vpc_id" {
  type        = string
  description = "VPC ID from the network stack."
}

variable "subnet_ids" {
  type        = list(string)
  description = "Private subnet IDs in at least two availability zones."
}

variable "endpoint_public_access" {
  type        = bool
  description = "Enable the public API endpoint."
  default     = false
}

variable "endpoint_public_access_cidrs" {
  type        = list(string)
  description = "CIDRs allowed to reach the public API endpoint."
  default     = []
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to the cluster and its dependencies."
  default     = {}
}
