terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.74"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.6"
    }
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = var.name
      ManagedBy = "terraform"
    }
  }
}

data "aws_availability_zones" "available" {
  #checkov:skip=CKV_AWS_394:Only names[0] is used once, and the subnet's AZ is then fixed in state, so a new AZ appearing cannot move resources
  state = "available"
}

# Latest Amazon Linux 2023 AMI in the selected region (no hardcoded AMI IDs)
data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-*-x86_64"]
  }
}

module "vpc" {
  source            = "./modules/vpc"
  name              = var.name
  vpc_cidr          = var.vpc_cidr
  subnet_cidr       = var.subnet_cidr
  availability_zone = data.aws_availability_zones.available.names[0]
}

module "ec2" {
  source          = "./modules/ec2"
  name            = var.name
  ami_id          = data.aws_ami.al2023.id
  instance_type   = var.instance_type
  subnet_id       = module.vpc.subnet_id
  vpc_id          = module.vpc.vpc_id
  ssh_cidr_blocks = var.ssh_cidr_blocks
}

module "s3" {
  source      = "./modules/s3"
  bucket_name = "${var.name}-${random_id.bucket.hex}"
}

resource "random_id" "bucket" {
  byte_length = 4
}
