variable "project_id" {
  type        = string
  description = "GCP project that owns this network."
}

variable "region" {
  type        = string
  description = "Subnet region."
}

variable "name" {
  type        = string
  description = "Network name."
}

variable "cidr" {
  type        = string
  description = "Address plan for this network."
}
