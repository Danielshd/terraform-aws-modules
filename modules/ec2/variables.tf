variable "name" {
  description = "Name prefix for resources"
  type        = string
}

variable "ami_id" {
  description = "AMI ID"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
}

variable "subnet_id" {
  description = "Subnet ID"
  type        = string
}

variable "vpc_id" {
  description = "VPC ID for the security group"
  type        = string
}

variable "ssh_cidr_blocks" {
  description = "CIDRs allowed to SSH. Empty = no SSH ingress (use SSM Session Manager)."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for c in var.ssh_cidr_blocks : try(cidrsubnet(c, 0, 0) == c && cidrnetmask(c) != "", false) && !endswith(c, "/0")])
    error_message = "ssh_cidr_blocks must be IPv4 network CIDRs like 203.0.113.0/24, and /0 (the whole internet) is not allowed."
  }
}
