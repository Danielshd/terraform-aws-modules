# Unit tests for modules/vpc (mocked AWS provider, nothing is created).

mock_provider "aws" {}

run "flow_logs_capture_all_traffic" {
  command = plan

  module {
    source = "./modules/vpc"
  }

  variables {
    name              = "test"
    vpc_cidr          = "10.0.0.0/16"
    subnet_cidr       = "10.0.1.0/24"
    availability_zone = "us-east-1a"
  }

  assert {
    condition     = aws_flow_log.this.traffic_type == "ALL"
    error_message = "Flow logs must record accepted and rejected traffic."
  }

  assert {
    condition     = aws_cloudwatch_log_group.flow_logs.retention_in_days == 365
    error_message = "Flow logs must be kept for the default 365 days."
  }

  assert {
    condition     = can(jsondecode(aws_iam_role.flow_logs.assume_role_policy).Statement[0].Condition.StringEquals["aws:SourceAccount"])
    error_message = "The flow logs role must only trust this account (confused-deputy protection)."
  }
}
