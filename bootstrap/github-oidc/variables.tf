variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "github_repository" {
  description = "owner/name of the repository allowed to assume the role"
  type        = string
  default     = "Danielshd/terraform-aws-modules"
}

variable "github_environment" {
  description = "GitHub environment the workflow job must run in"
  type        = string
  default     = "sandbox"
}

variable "resource_prefix" {
  description = "Name prefix of the IAM roles and instance profiles the CI role may manage (matches var.name in the root module)"
  type        = string
  default     = "tf-demo"
}
