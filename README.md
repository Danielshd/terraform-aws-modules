# terraform-aws-modules

![Terraform CI](https://github.com/Danielshd/terraform-aws-modules/actions/workflows/terraform.yml/badge.svg)

Modular Terraform that provisions a small, secure-by-default AWS environment: a VPC with flow logs, an EC2 instance you reach through SSM (no SSH keys, no open ports) and an encrypted S3 bucket. CI runs format, validation, unit tests (`terraform test` with a mocked AWS provider) and a Checkov security scan that **fails the build** on every push, and can run an ephemeral apply-then-destroy test on demand using GitHub OIDC (no stored AWS keys).

## Architecture

```mermaid
flowchart LR
  subgraph VPC["VPC 10.0.0.0/16"]
    subgraph Subnet["Public subnet 10.0.1.0/24"]
      EC2["EC2 (Amazon Linux 2023)<br/>IMDSv2, encrypted root,<br/>no inbound, HTTPS-only egress"]
    end
    RT["Route table"] --> IGW["Internet gateway"]
  end
  Subnet --- RT
  VPC -. flow logs .-> CW[("CloudWatch Logs<br/>365-day retention")]
  You(["You"]) -- "aws ssm start-session" --> EC2
  S3[("S3 bucket<br/>versioned, SSE-KMS,<br/>lifecycle, public access blocked")]
```

## Modules

| Module | Creates | Notes |
| --- | --- | --- |
| `modules/vpc` | VPC, public subnet, internet gateway, route table, flow logs | Default security group locked down; flow logs go to CloudWatch through an IAM role scoped to that one log group |
| `modules/ec2` | EC2 instance, security group and rules, instance role | SSM Session Manager instead of SSH, IMDSv2 required, encrypted gp3 root, detailed monitoring, egress limited to HTTPS, SSH CIDRs validated (`/0` rejected) |
| `modules/s3` | S3 bucket | Versioning, SSE-KMS with bucket keys, old versions expire after 30 days, all public access blocked |
| `bootstrap/github-oidc` | GitHub OIDC provider and CI role | Applied once by hand. The role trusts only this repo's `sandbox` environment and can manage only `tf-demo-*` IAM roles |

The AMI is looked up at plan time (latest Amazon Linux 2023), so there are no hardcoded AMI IDs.

## CI/CD

| Trigger | What runs | Touches AWS? |
| --- | --- | --- |
| Push / pull request | `terraform fmt`, `validate`, `terraform test`, Checkov scan (fails on findings) | No |
| Manual run, `plan` | Plan against the account | Read-only |
| Manual run, `ephemeral-test` | Apply → print outputs → destroy (destroy always runs) | Yes, short-lived |

Every action is pinned to a commit SHA, and Dependabot keeps actions and providers current.

### Accepted risks

Checkov fails the build on any finding. These checks are skipped on purpose, with the reason written next to the resource:

| Check | Resource | Why it is accepted |
| --- | --- | --- |
| `CKV_AWS_130` public IP by default | public subnet | No NAT gateway cost for a demo; the instance has no inbound rules and is reached through SSM |
| `CKV_AWS_158` KMS for logs | flow log group | Encrypted with the service key; a customer-managed key is out of scope |
| `CKV_AWS_18` access logging | S3 bucket | Needs a second, dedicated log bucket |
| `CKV_AWS_144` cross-region replication | S3 bucket | Doubles cost, not needed for demo data |
| `CKV2_AWS_62` event notifications | S3 bucket | Nothing consumes them in this design |
| `CKV_AWS_394` AZ data source | `aws_availability_zones` | Only the first AZ is used once; it is then fixed in state |

## Tests

`tests/` holds unit tests for each module, run with `terraform test`. The AWS provider is mocked, so they need no credentials and create nothing.

```bash
terraform init -backend=false
terraform test
```

| File | Checks |
| --- | --- |
| `tests/ec2.tftest.hcl` | No inbound rule by default; one SSH rule per given CIDR; `0.0.0.0/0`, malformed CIDRs and CIDRs with host bits are rejected; egress is HTTPS only; IMDSv2 required; root volume encrypted; SSM policy attached |
| `tests/s3.tftest.hcl` | All four public access block settings on; SSE-KMS; versioning on; old versions expire after 30 days |
| `tests/vpc.tftest.hcl` | Flow logs record all traffic and are kept 365 days; the flow logs role only trusts this account |

Security group rules are separate `aws_vpc_security_group_ingress_rule` / `egress_rule` resources rather than inline blocks. That is the provider's recommended pattern, and it also makes the rules known at plan time, so the tests can check them.

## One-time AWS setup (OIDC)

```bash
cd bootstrap/github-oidc
terraform init
terraform apply                # with your own admin credentials, once
terraform output role_arn      # save as the AWS_TERRAFORM_ROLE_ARN repository secret
```

Also add an `AWS_REGION` secret and a `sandbox` environment in the repository settings (add yourself as a required reviewer for an approval step before anything touches AWS).

## Usage

```bash
git clone https://github.com/Danielshd/terraform-aws-modules.git
cd terraform-aws-modules
terraform init
terraform plan
terraform apply
aws ssm start-session --target "$(terraform output -raw ec2_instance_id)"
terraform destroy
```

## Inputs

| Variable | Default | Description |
| --- | --- | --- |
| `name` | `tf-demo` | Name prefix for all resources |
| `aws_region` | `us-east-1` | AWS region |
| `vpc_cidr` | `10.0.0.0/16` | VPC CIDR |
| `subnet_cidr` | `10.0.1.0/24` | Public subnet CIDR |
| `instance_type` | `t3.micro` | EC2 instance type |
| `ssh_cidr_blocks` | `[]` | IPv4 CIDRs allowed to SSH (empty = port 22 closed; use SSM). `/0` and malformed CIDRs are rejected |

## Next steps

- Remote state in S3 with native state locking
- Private subnet with VPC endpoints for SSM, so the instance needs no public IP
- Integration tests: a `command = apply` test run against the sandbox account from the manual workflow

## Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| `Not authorized to perform sts:AssumeRoleWithWebIdentity` | Job not in the `sandbox` environment, or wrong repo in the trust policy | Check `github_repository` / `github_environment` in `bootstrap/github-oidc` |
| `AccessDenied` on `iam:CreateRole` | `var.name` does not start with the bootstrap `resource_prefix` | Keep both at `tf-demo`, or change them together |
| `aws ssm start-session` says target not connected | Agent still starting, or no HTTPS egress | Wait about 2 minutes after apply; egress on 443 is required |
| Checkov fails after a Dependabot bump | A newer Checkov added a check | Fix the resource, or skip inline with a written reason |

## License

[MIT](LICENSE)
