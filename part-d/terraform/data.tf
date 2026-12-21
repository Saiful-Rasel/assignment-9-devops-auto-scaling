# Discover available AZs dynamically in the selected region.
data "aws_availability_zones" "available" {
  state = "available"
}

# Latest Amazon Linux 2023 AMI.
data "aws_ssm_parameter" "amazon_linux_2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

# Discover the latest available minor version of PostgreSQL 
variable "database_engine_version" {
  description = "PostgreSQL engine version available in the selected AWS region"
  type        = string
  default     = "17.6"
}
