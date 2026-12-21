# =========================================================
# BACKEND AUTO SCALING GROUP
# =========================================================

resource "aws_autoscaling_group" "backend" {
  name = "${local.name}-backend-asg"

  # Keep backend instances distributed across private subnets.
  vpc_zone_identifier = aws_subnet.private[*].id

  min_size         = var.backend_min_size
  desired_capacity = var.backend_desired_capacity
  max_size         = var.backend_max_size

  # Wait for the application and ALB health checks.
  health_check_type         = "ELB"
  health_check_grace_period = 300

  # Register instances automatically with the backend ALB.
  target_group_arns = [
    aws_lb_target_group.backend.arn
  ]

  # Use the Launch Template created earlier.
  launch_template {
    id      = aws_launch_template.backend.id
    version = tostring(aws_launch_template.backend.latest_version)
  }

  # Allow Terraform to manage desired capacity changes.
  lifecycle {
    ignore_changes = [
      desired_capacity
    ]
  }

  # Give newly launched instances time to become healthy.
  wait_for_capacity_timeout = "10m"

  # Automatically replace unhealthy instances.
  force_delete = false

  # Tags propagate to EC2 instances launched by this ASG.
  tag {
    key                 = "Name"
    value               = "${local.name}-backend"
    propagate_at_launch = true
  }

  tag {
    key                 = "Project"
    value               = var.project_name
    propagate_at_launch = true
  }

  tag {
    key                 = "Environment"
    value               = var.environment
    propagate_at_launch = true
  }

  tag {
    key                 = "ManagedBy"
    value               = "Terraform"
    propagate_at_launch = true
  }

  depends_on = [
    aws_lb_listener.http
  ]
}
