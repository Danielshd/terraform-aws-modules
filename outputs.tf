output "vpc_id" {
  description = "ID of the VPC"
  value       = module.vpc.vpc_id
}

output "subnet_id" {
  description = "ID of the public subnet"
  value       = module.vpc.subnet_id
}

output "ec2_instance_id" {
  description = "Instance ID (connect with: aws ssm start-session --target <id>)"
  value       = module.ec2.instance_id
}

output "ec2_public_ip" {
  description = "Public IP of the EC2 instance"
  value       = module.ec2.public_ip
}

output "s3_bucket" {
  description = "Name of the S3 bucket"
  value       = module.s3.bucket_name
}
