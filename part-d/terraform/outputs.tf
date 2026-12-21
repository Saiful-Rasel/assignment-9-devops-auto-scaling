output "vpc_id" {
  description = "Part D VPC ID"
  value       = aws_vpc.main.id
}

output "vpc_cidr" {
  description = "VPC CIDR block"
  value       = aws_vpc.main.cidr_block
}

output "availability_zones" {
  description = "Availability Zones used"
  value       = local.availability_zones
}

output "public_subnet_ids" {
  description = "Public subnet IDs for ALB"
  value       = aws_subnet.public[*].id
}

output "private_app_subnet_ids" {
  description = "Private application subnet IDs for Backend ASG"
  value       = aws_subnet.private[*].id
}

output "database_subnet_ids" {
  description = "Isolated database subnet IDs for RDS"
  value       = aws_subnet.database[*].id
}

output "nat_gateway_id" {
  description = "NAT Gateway ID"
  value       = aws_nat_gateway.main.id
}

output "alb_security_group_id" {
  description = "Public ALB security group ID"
  value       = aws_security_group.alb.id
}

output "backend_security_group_id" {
  description = "Backend EC2 security group ID"
  value       = aws_security_group.backend.id
}

output "database_security_group_id" {
  description = "RDS security group ID"
  value       = aws_security_group.database.id
}

output "backend_ec2_role_arn" {
  description = "IAM role ARN attached to backend EC2"
  value       = aws_iam_role.backend_ec2.arn
}

output "backend_instance_profile_name" {
  description = "Instance profile name for backend Launch Template"
  value       = aws_iam_instance_profile.backend.name
}

output "codedeploy_role_arn" {
  description = "CodeDeploy service role ARN"
  value       = aws_iam_role.codedeploy.arn
}

output "codebuild_role_arn" {
  description = "CodeBuild service role ARN"
  value       = aws_iam_role.codebuild.arn
}

output "codepipeline_role_arn" {
  description = "CodePipeline service role ARN"
  value       = aws_iam_role.codepipeline.arn
}

output "backend_alb_arn" {
  description = "Backend Application Load Balancer ARN"
  value       = aws_lb.backend.arn
}

output "backend_alb_dns_name" {
  description = "Public DNS name of backend ALB"
  value       = aws_lb.backend.dns_name
}

output "backend_alb_zone_id" {
  description = "ALB hosted zone ID"
  value       = aws_lb.backend.zone_id
}

output "backend_target_group_arn" {
  description = "Backend target group ARN"
  value       = aws_lb_target_group.backend.arn
}

output "backend_launch_template_id" {
  description = "Backend Launch Template ID"
  value       = aws_launch_template.backend.id
}

output "backend_launch_template_latest_version" {
  description = "Latest version of backend Launch Template"
  value       = aws_launch_template.backend.latest_version
}

output "backend_asg_name" {
  description = "Backend Auto Scaling Group name"
  value       = aws_autoscaling_group.backend.name
}

output "backend_asg_arn" {
  description = "Backend Auto Scaling Group ARN"
  value       = aws_autoscaling_group.backend.arn
}

output "backend_asg_min_size" {
  description = "Minimum backend ASG capacity"
  value       = aws_autoscaling_group.backend.min_size
}

output "backend_asg_max_size" {
  description = "Maximum backend ASG capacity"
  value       = aws_autoscaling_group.backend.max_size
}

# =========================================================
# RDS OUTPUTS
# =========================================================











# =========================================================
# RDS OUTPUTS
# =========================================================

output "database_identifier" {
  description = "RDS instance identifier"
  value       = aws_db_instance.backend.identifier
}

output "database_endpoint" {
  description = "RDS PostgreSQL endpoint hostname"
  value       = aws_db_instance.backend.address
}

output "database_port" {
  description = "RDS PostgreSQL port"
  value       = aws_db_instance.backend.port
}

output "database_name" {
  description = "Initial PostgreSQL database name"
  value       = aws_db_instance.backend.db_name
}

output "database_master_secret_arn" {
  description = "AWS Secrets Manager ARN containing the RDS master credentials"
  value       = aws_db_instance.backend.master_user_secret[0].secret_arn
  sensitive   = true
}

# =========================================================
# CI/CD ARTIFACT BUCKET
# =========================================================

output "artifact_bucket_name" {
  description = "S3 bucket used by CodePipeline and CodeBuild"
  value       = aws_s3_bucket.artifacts.bucket
}

output "artifact_bucket_arn" {
  description = "ARN of the CI/CD artifact bucket"
  value       = aws_s3_bucket.artifacts.arn
}
