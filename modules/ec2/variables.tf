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
}
