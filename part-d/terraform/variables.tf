variable "aws_region" {
  description = "AWS region for Part D infrastructure"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "bmi-backend-cicd"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "vpc_cidr" {
  description = "CIDR range for the new VPC"
  type        = string
  default     = "10.20.0.0/16"
}

variable "availability_zone_count" {
  description = "Number of Availability Zones"
  type        = number
  default     = 2

  validation {
    condition     = var.availability_zone_count >= 2 && var.availability_zone_count <= 3
    error_message = "Use between 2 and 3 Availability Zones."
  }
}

variable "public_subnet_cidrs" {
  description = "Public subnet CIDRs"
  type        = list(string)
  default     = ["10.20.1.0/24", "10.20.2.0/24"]
}

variable "private_subnet_cidrs" {
  description = "Private backend subnet CIDRs"
  type        = list(string)
  default     = ["10.20.11.0/24", "10.20.12.0/24"]
}

variable "backend_port" {
  description = "Backend application port"
  type        = number
  default     = 3000
}

variable "backend_instance_type" {
  description = "EC2 instance type for backend ASG"
  type        = string
  default     = "t3.micro"
}

variable "backend_min_size" {
  description = "Minimum backend ASG capacity"
  type        = number
  default     = 2
}

variable "backend_desired_capacity" {
  description = "Desired backend ASG capacity"
  type        = number
  default     = 2
}

variable "backend_max_size" {
  description = "Maximum backend ASG capacity"
  type        = number
  default     = 4
}

variable "github_owner" {
  description = "GitHub repository owner"
  type        = string
}

variable "github_repo" {
  description = "GitHub repository name"
  type        = string
}

variable "github_branch" {
  description = "GitHub source branch"
  type        = string
  default     = "main"
}

variable "github_connection_arn" {
  description = "Existing AWS CodeStar Connection ARN"
  type        = string
  sensitive   = true
}

variable "database_endpoint" {
  description = "Existing PostgreSQL/Aurora endpoint hostname"
  type        = string
  default     = null
}

variable "database_port" {
  description = "Database port"
  type        = number
  default     = 5432
}

variable "database_subnet_cidrs" {
  description = "Private isolated subnet CIDRs for RDS"
  type        = list(string)
  default     = ["10.20.21.0/24", "10.20.22.0/24"]
}

# =========================================================
# RDS POSTGRESQL CONFIGURATION
# =========================================================

variable "database_name" {
  description = "Initial PostgreSQL database name"
  type        = string
  default     = "bmidb"
}

variable "database_username" {
  description = "RDS master username"
  type        = string
  default     = "bmiadmin"
}

variable "database_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.micro"
}

variable "database_allocated_storage" {
  description = "Initial RDS storage in GB"
  type        = number
  default     = 20
}

variable "database_max_allocated_storage" {
  description = "Maximum autoscaled RDS storage in GB"
  type        = number
  default     = 100
}

variable "database_multi_az" {
  description = "Whether to enable Multi-AZ RDS deployment"
  type        = bool
  default     = false
}

variable "database_backup_retention_period" {
  description = "Automated backup retention in days"
  type        = number
  default     = 7
}
