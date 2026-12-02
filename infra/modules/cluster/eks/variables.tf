variable "cluster_name" {
  type        = string
  description = "EKS cluster name. Also used as a prefix for IAM roles, so it must be 45 characters or fewer."

  validation {
    condition     = can(regex("^[0-9A-Za-z][A-Za-z0-9-_]*$", var.cluster_name)) && length(var.cluster_name) <= 45
    error_message = "cluster_name must start with a letter or digit, contain only letters, digits, hyphens, and underscores, and be at most 45 characters."
  }
}

variable "cluster_version" {
  type        = string
  description = "Control plane Kubernetes version, such as 1.33. Upgrade this alone, then node groups, then add-ons."

  validation {
    condition     = can(regex("^1\\.(2[5-9]|[3-9][0-9])$", var.cluster_version))
    error_message = "cluster_version must be an EKS minor version of 1.25 or newer, such as 1.33."
  }
}

variable "vpc_id" {
  type        = string
  description = "VPC that owns the subnets. Recorded for callers; EKS places control plane ENIs in subnet_ids."
}

variable "subnet_ids" {
  type        = list(string)
  description = "Private subnet IDs in at least two availability zones. Control plane ENIs and node groups use these unless a node group sets its own subnet_ids."

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "Provide at least two subnet IDs in different availability zones."
  }
}

variable "endpoint_private_access" {
  type        = bool
  description = "Enable the private API endpoint. Defaults to true."
  default     = true
}

variable "endpoint_public_access" {
  type        = bool
  description = "Enable the public API endpoint. Defaults to false. When true, set endpoint_public_access_cidrs."
  default     = false

  validation {
    condition     = var.endpoint_private_access || var.endpoint_public_access
    error_message = "Enable the private endpoint, the public endpoint, or both."
  }
}

variable "endpoint_public_access_cidrs" {
  type        = list(string)
  description = "CIDR blocks allowed to reach the public API endpoint. Required when endpoint_public_access is true."
  default     = []

  validation {
    condition     = !var.endpoint_public_access || length(var.endpoint_public_access_cidrs) > 0
    error_message = "Set endpoint_public_access_cidrs when the public API endpoint is enabled."
  }
}

variable "additional_security_group_ids" {
  type        = list(string)
  description = "Extra security groups for the control plane cross-account ENIs. EKS still creates its own cluster security group."
  default     = []
}

variable "service_ipv4_cidr" {
  type        = string
  description = "CIDR for Kubernetes service IPs. Null lets EKS choose. Changing it recreates the cluster."
  default     = null

  validation {
    condition     = var.service_ipv4_cidr == null || can(cidrhost(var.service_ipv4_cidr, 0))
    error_message = "service_ipv4_cidr must be a valid CIDR, or null."
  }
}

variable "authentication_mode" {
  type        = string
  description = "EKS authentication mode. API_AND_CONFIG_MAP keeps aws-auth working alongside access entries."
  default     = "API_AND_CONFIG_MAP"

  validation {
    condition     = contains(["CONFIG_MAP", "API", "API_AND_CONFIG_MAP"], var.authentication_mode)
    error_message = "authentication_mode must be CONFIG_MAP, API, or API_AND_CONFIG_MAP."
  }
}

variable "bootstrap_cluster_creator_admin_permissions" {
  type        = bool
  description = "Grant the IAM principal that creates the cluster admin access. Applies only at creation."
  default     = true
}

variable "enabled_cluster_log_types" {
  type        = list(string)
  description = "Control plane log types to send to CloudWatch. Empty disables logging."
  default     = ["api", "audit", "authenticator"]

  validation {
    condition = alltrue([
      for log_type in var.enabled_cluster_log_types : contains(
        ["api", "audit", "authenticator", "controllerManager", "scheduler"],
        log_type,
      )
    ])
    error_message = "enabled_cluster_log_types must be a subset of api, audit, authenticator, controllerManager, and scheduler."
  }
}

variable "cluster_log_retention_in_days" {
  type        = number
  description = "Retention for the EKS control plane log group."
  default     = 30

  validation {
    condition = contains(
      [1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653],
      var.cluster_log_retention_in_days,
    )
    error_message = "cluster_log_retention_in_days must be a CloudWatch Logs retention value."
  }
}

variable "deletion_protection" {
  type        = bool
  description = "Block cluster deletion until this is set back to false."
  default     = false
}

variable "force_update_version" {
  type        = bool
  description = "Override control plane upgrade readiness checks. Leave false unless an upgrade is stuck."
  default     = false
}

variable "allow_kubernetes_downgrade" {
  type        = bool
  description = "Bypass the minor-version guards. EKS still rejects a control plane downgrade."
  default     = false
}

variable "upgrade_support_type" {
  type        = string
  description = "STANDARD ends in an automatic upgrade. EXTENDED keeps the version longer and costs more."
  default     = "STANDARD"

  validation {
    condition     = contains(["STANDARD", "EXTENDED"], var.upgrade_support_type)
    error_message = "upgrade_support_type must be STANDARD or EXTENDED."
  }
}

variable "kms_key_arn" {
  type        = string
  description = "Existing symmetric KMS key for Kubernetes secret encryption. Null creates a key. The key policy must allow the cluster IAM role."
  default     = null
}

variable "kms_key_deletion_window_in_days" {
  type        = number
  description = "Deletion window for the module-created KMS key."
  default     = 7

  validation {
    condition     = var.kms_key_deletion_window_in_days >= 7 && var.kms_key_deletion_window_in_days <= 30
    error_message = "kms_key_deletion_window_in_days must be between 7 and 30."
  }
}

variable "node_groups" {
  type = map(object({
    kubernetes_version         = string
    instance_types             = optional(list(string), ["m6i.large"])
    ami_type                   = optional(string, "AL2023_x86_64_STANDARD")
    capacity_type              = optional(string, "ON_DEMAND")
    disk_size                  = optional(number, 20)
    min_size                   = number
    max_size                   = number
    desired_size               = number
    subnet_ids                 = optional(list(string))
    labels                     = optional(map(string), {})
    max_unavailable            = optional(number)
    max_unavailable_percentage = optional(number)
    force_update_version       = optional(bool, false)
    taints = optional(list(object({
      key    = string
      value  = optional(string)
      effect = string
    })), [])
    launch_template = optional(object({
      id      = optional(string)
      name    = optional(string)
      version = string
    }))
  }))
  description = "Managed node groups keyed by name. kubernetes_version is independent of the control plane so upgrades stay staged."

  validation {
    condition     = length(var.node_groups) > 0
    error_message = "Create at least one managed node group. CoreDNS and the EBS CSI driver schedule onto these nodes."
  }

  validation {
    condition = alltrue([
      for name, group in var.node_groups : can(regex("^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$", name))
    ])
    error_message = "Node group names must start with a letter or digit and be at most 63 characters."
  }

  validation {
    condition = alltrue([
      for group in var.node_groups : can(regex("^1\\.(2[5-9]|[3-9][0-9])$", group.kubernetes_version))
    ])
    error_message = "Each node group kubernetes_version must be an EKS minor version of 1.25 or newer."
  }

  validation {
    condition = alltrue([
      for group in var.node_groups : contains(["ON_DEMAND", "SPOT"], group.capacity_type)
    ])
    error_message = "capacity_type must be ON_DEMAND or SPOT."
  }

  validation {
    condition = alltrue([
      for group in var.node_groups : alltrue([
        for taint in group.taints : contains(["NO_SCHEDULE", "NO_EXECUTE", "PREFER_NO_SCHEDULE"], taint.effect)
      ])
    ])
    error_message = "Node taint effects must be NO_SCHEDULE, NO_EXECUTE, or PREFER_NO_SCHEDULE."
  }
}

variable "addons" {
  type = map(object({
    version                     = optional(string)
    resolve_conflicts_on_create = optional(string)
    resolve_conflicts_on_update = optional(string)
    service_account_role_arn    = optional(string)
    configuration_values        = optional(string)
  }))
  description = "Pins and settings for vpc-cni, coredns, kube-proxy, and aws-ebs-csi-driver. Each version is required. The module creates IRSA roles for vpc-cni and aws-ebs-csi-driver unless service_account_role_arn is set."
  default     = {}

  validation {
    condition = length(setsubtract(toset(keys(var.addons)), toset([
      "vpc-cni",
      "coredns",
      "kube-proxy",
      "aws-ebs-csi-driver",
    ]))) == 0
    error_message = "addons keys must be vpc-cni, coredns, kube-proxy, or aws-ebs-csi-driver."
  }
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to resources this module creates."
  default     = {}
}
