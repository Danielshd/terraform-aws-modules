# Unit tests for modules/ec2. The AWS provider is mocked, so nothing is
# created and no credentials are needed.

mock_provider "aws" {}

variables {
  name          = "test"
  ami_id        = "ami-12345678"
  instance_type = "t3.micro"
  subnet_id     = "subnet-12345678"
  vpc_id        = "vpc-12345678"
}

run "no_ssh_by_default" {
  command = plan

  module {
    source = "./modules/ec2"
  }

  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.ssh) == 0
    error_message = "Without ssh_cidr_blocks there must be no inbound rules."
  }

  assert {
    condition     = aws_vpc_security_group_egress_rule.https.from_port == 443 && aws_vpc_security_group_egress_rule.https.to_port == 443
    error_message = "Outbound traffic must be limited to HTTPS."
  }
}

run "ssh_only_from_given_cidrs" {
  command = plan

  module {
    source = "./modules/ec2"
  }

  variables {
    ssh_cidr_blocks = ["203.0.113.10/32", "198.51.100.0/24"]
  }

  assert {
    condition     = length(aws_vpc_security_group_ingress_rule.ssh) == 2
    error_message = "Expected one inbound rule per CIDR."
  }

  assert {
    condition     = alltrue([for r in aws_vpc_security_group_ingress_rule.ssh : r.from_port == 22 && r.to_port == 22])
    error_message = "Inbound rules must open port 22 only."
  }

  assert {
    condition     = aws_vpc_security_group_ingress_rule.ssh["203.0.113.10/32"].cidr_ipv4 == "203.0.113.10/32"
    error_message = "Each rule must use its own CIDR."
  }
}

run "rejects_ssh_from_the_internet" {
  command = plan

  module {
    source = "./modules/ec2"
  }

  variables {
    ssh_cidr_blocks = ["0.0.0.0/0"]
  }

  expect_failures = [var.ssh_cidr_blocks]
}

run "rejects_invalid_cidr" {
  command = plan

  module {
    source = "./modules/ec2"
  }

  variables {
    ssh_cidr_blocks = ["10.0.0.300/32"]
  }

  expect_failures = [var.ssh_cidr_blocks]
}

run "rejects_cidr_with_host_bits" {
  command = plan

  module {
    source = "./modules/ec2"
  }

  variables {
    ssh_cidr_blocks = ["10.0.0.5/24"]
  }

  expect_failures = [var.ssh_cidr_blocks]
}

run "instance_is_hardened" {
  command = plan

  module {
    source = "./modules/ec2"
  }

  assert {
    condition     = aws_instance.this.metadata_options[0].http_tokens == "required"
    error_message = "IMDSv2 must be required."
  }

  assert {
    condition     = aws_instance.this.root_block_device[0].encrypted
    error_message = "The root volume must be encrypted."
  }

  assert {
    condition     = aws_iam_role_policy_attachment.ssm.policy_arn == "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
    error_message = "The instance role must allow SSM Session Manager."
  }
}
