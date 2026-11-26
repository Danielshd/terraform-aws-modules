# terraform-aws-modules

![Terraform CI](https://github.com/Danielshd/terraform-aws-modules/actions/workflows/terraform.yml/badge.svg)

Modular Terraform that provisions a small, secure-by-default AWS environment: a VPC with a public subnet, an EC2 instance and an S3 bucket. CI runs format, validation and a Checkov security scan on every push, and can run an ephemeral apply-then-destroy test on demand.

## Architecture

```mermaid
flowchart LR
  subgraph VPC["VPC 10.0.0.0/16"]
    subgraph Subnet["Public subnet 10.0.1.0/24"]
      EC2["EC2 (Amazon Linux 2023)<br/>IMDSv2, encrypted root"]
    end
    RT["Route table"] --> IGW["Internet gateway"]
  end
  Subnet --- RT
  S3[("S3 bucket<br/>versioned, encrypted,<br/>public access blocked")]
```

## Modules

| Module | Creates | Notes |
| --- | --- | --- |
| `modules/vpc` | VPC, public subnet, internet gateway, route table | DNS hostnames on; AZ picked from the region |
| `modules/ec2` | EC2 instance, security group | IMDSv2 required, encrypted gp3 root volume, SSH closed unless you pass `ssh_cidr_blocks` |
| `modules/s3` | S3 bucket | Versioning, SSE (AES256), all public access blocked |

The AMI is looked up at plan time (latest Amazon Linux 2023), so there are no hardcoded AMI IDs.

## CI/CD

| Trigger | What runs | Touches AWS? |
| --- | --- | --- |
| Push / pull request | `terraform fmt`, `validate`, Checkov scan | No |
| Manual run, `plan` | Plan against the account | Read-only |
| Manual run, `ephemeral-test` | Apply → print outputs → destroy (destroy always runs) | Yes, short-lived |

## Usage

```bash
git clone https://github.com/Danielshd/terraform-aws-modules.git
cd terraform-aws-modules
terraform init
terraform plan
terraform apply          # optional: -var='ssh_cidr_blocks=["203.0.113.10/32"]'
terraform output
terraform destroy
```

## Inputs

| Variable | Default | Description |
| --- | --- | --- |
| `aws_region` | `us-east-1` | AWS region |
| `vpc_cidr` | `10.0.0.0/16` | VPC CIDR |
| `subnet_cidr` | `10.0.1.0/24` | Public subnet CIDR |
| `instance_type` | `t3.micro` | EC2 instance type |
| `ssh_cidr_blocks` | `[]` | CIDRs allowed to SSH (empty = port 22 closed) |

## Next steps

- Remote state in S3 with DynamoDB locking
- GitHub OIDC role instead of static AWS keys
- Private subnet + NAT for the instance, SSM Session Manager instead of SSH
