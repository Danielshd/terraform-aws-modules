resource "aws_security_group" "this" {
  name_prefix = "${var.name}-ec2-"
  description = "EC2 instance security group"
  vpc_id      = var.vpc_id

  # SSH is closed unless you pass explicit CIDRs (never 0.0.0.0/0).
  # The normal way in is SSM Session Manager, which needs no inbound port.
  dynamic "ingress" {
    for_each = length(var.ssh_cidr_blocks) > 0 ? [1] : []
    content {
      description = "SSH from allowed CIDRs"
      from_port   = 22
      to_port     = 22
      protocol    = "tcp"
      cidr_blocks = var.ssh_cidr_blocks
    }
  }

  # HTTPS only: enough for SSM and the Amazon Linux package repos.
  # DNS and NTP go to the VPC resolver and link-local services, which security groups do not filter.
  egress {
    description = "HTTPS out (SSM, package updates)"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  lifecycle {
    create_before_destroy = true
  }
}

# Instance role: SSM Session Manager access instead of SSH keys
resource "aws_iam_role" "this" {
  name_prefix = "${var.name}-ec2-"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.this.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_instance_profile" "this" {
  name_prefix = "${var.name}-ec2-"
  role        = aws_iam_role.this.name
}

resource "aws_instance" "this" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [aws_security_group.this.id]
  iam_instance_profile   = aws_iam_instance_profile.this.name
  monitoring             = true
  ebs_optimized          = true

  # Require IMDSv2 (blocks SSRF-style metadata credential theft)
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    encrypted   = true
    volume_type = "gp3"
  }

  tags = {
    Name = "${var.name}-ec2"
  }
}
