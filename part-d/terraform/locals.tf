locals {
  # Centralized naming convention.
  name = "${var.project_name}-${var.environment}"

  project_name = var.project_name

  # Discover AZs dynamically instead of hardcoding AZ names.
  availability_zones = slice(
    data.aws_availability_zones.available.names,
    0,
    var.availability_zone_count
  )

  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "Terraform"
  }
}
