variable "region" {
  type        = string
  description = "AWS region."
}

variable "name" {
  type        = string
  description = "Network name."
}

variable "cidr" {
  type        = string
  description = "VPC CIDR."
}

variable "tags" {
  type        = map(string)
  description = "Tags applied to every resource."
  default     = {}
}
