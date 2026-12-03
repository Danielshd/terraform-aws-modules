# One-time setup, applied by hand with your own admin credentials:
# lets this repository's GitHub Actions assume an AWS role with short-lived
# credentials (OIDC) instead of storing access keys as secrets.

terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

data "aws_caller_identity" "current" {}

locals {
  account_id = data.aws_caller_identity.current.account_id
}

resource "aws_iam_openid_connect_provider" "github" {
  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]
}

resource "aws_iam_role" "terraform_ci" {
  name = "github-terraform-ci"

  # Only workflow jobs from this repo that run in the chosen GitHub environment
  # can assume the role: not forks, not other branches without the environment.
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Federated = aws_iam_openid_connect_provider.github.arn }
      Action    = "sts:AssumeRoleWithWebIdentity"
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub" = "repo:${var.github_repository}:environment:${var.github_environment}"
        }
      }
    }]
  })

  max_session_duration = 3600
}

# Everything except IAM, Organizations and account management
resource "aws_iam_role_policy_attachment" "power_user" {
  role       = aws_iam_role.terraform_ci.name
  policy_arn = "arn:aws:iam::aws:policy/PowerUserAccess"
}

# IAM, but only for the roles and instance profiles this project creates
resource "aws_iam_role_policy" "scoped_iam" {
  name = "manage-project-iam-only"
  role = aws_iam_role.terraform_ci.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ProjectRolesOnly"
        Effect = "Allow"
        Action = [
          "iam:CreateRole", "iam:DeleteRole", "iam:GetRole", "iam:TagRole", "iam:UntagRole",
          "iam:UpdateAssumeRolePolicy", "iam:ListRolePolicies", "iam:ListAttachedRolePolicies",
          "iam:PutRolePolicy", "iam:GetRolePolicy", "iam:DeleteRolePolicy",
          "iam:AttachRolePolicy", "iam:DetachRolePolicy", "iam:PassRole",
          "iam:ListInstanceProfilesForRole",
        ]
        Resource = "arn:aws:iam::${local.account_id}:role/${var.resource_prefix}-*"
      },
      {
        Sid    = "ProjectInstanceProfilesOnly"
        Effect = "Allow"
        Action = [
          "iam:CreateInstanceProfile", "iam:DeleteInstanceProfile", "iam:GetInstanceProfile",
          "iam:AddRoleToInstanceProfile", "iam:RemoveRoleFromInstanceProfile", "iam:TagInstanceProfile",
        ]
        Resource = "arn:aws:iam::${local.account_id}:instance-profile/${var.resource_prefix}-*"
      },
    ]
  })
}

output "role_arn" {
  description = "Store as the AWS_TERRAFORM_ROLE_ARN repository secret"
  value       = aws_iam_role.terraform_ci.arn
}
