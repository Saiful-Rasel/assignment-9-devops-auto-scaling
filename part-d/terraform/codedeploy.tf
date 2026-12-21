# =========================================================
# CODEDEPLOY APPLICATION
# =========================================================

resource "aws_codedeploy_app" "backend" {
  name             = "${local.name}-backend-app"
  compute_platform = "Server"

  tags = local.common_tags
}

# =========================================================
# CODEDEPLOY DEPLOYMENT GROUP
# Connects CodeDeploy to Backend ASG and ALB Target Group.
# =========================================================

resource "aws_codedeploy_deployment_group" "backend" {
  app_name              = aws_codedeploy_app.backend.name
  deployment_group_name = "${local.name}-backend-dg"
  service_role_arn      = aws_iam_role.codedeploy.arn

  # Deploy one EC2 instance at a time.
  deployment_config_name = "CodeDeployDefault.OneAtATime"

  # Automatically deploy to instances belonging to this ASG.
  autoscaling_groups = [
    aws_autoscaling_group.backend.name
  ]

  # Remove instances from ALB traffic during deployment.
  deployment_style {
    deployment_type   = "IN_PLACE"
    deployment_option = "WITH_TRAFFIC_CONTROL"
  }

  # Integrate CodeDeploy with the existing ALB target group.
  load_balancer_info {
    target_group_info {
      name = aws_lb_target_group.backend.name
    }
  }

  # Roll back automatically if a deployment fails.
  auto_rollback_configuration {
    enabled = true

    events = [
      "DEPLOYMENT_FAILURE"
    ]
  }

  # Update outdated ASG instances with the latest revision.
  outdated_instances_strategy = "UPDATE"

  tags = local.common_tags

  depends_on = [
    aws_iam_role_policy_attachment.codedeploy_service,
    aws_autoscaling_group.backend,
    aws_lb_listener.http
  ]
}
