# =========================================================
# APPLICATION LOAD BALANCER
# Public ALB deployed across two Availability Zones.
# =========================================================

resource "aws_lb" "backend" {
  name               = "${local.name}-alb"
  internal           = false
  load_balancer_type = "application"

  security_groups = [
    aws_security_group.alb.id
  ]

  # ALB uses both public subnets.
  subnets = aws_subnet.public[*].id

  enable_deletion_protection = false
  enable_http2               = true

  tags = {
    Name = "${local.name}-alb"
    Tier = "Public"
  }
}

# =========================================================
# BACKEND TARGET GROUP
# Backend EC2 instances register with this target group.
# =========================================================

resource "aws_lb_target_group" "backend" {
  name        = "${local.name}-tg"
  port        = var.backend_port
  protocol    = "HTTP"
  vpc_id      = aws_vpc.main.id
  target_type = "instance"

  # Health check determines whether an instance can receive traffic.
  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 3
    interval            = 15
    timeout             = 5
    path                = "/health"
    port                = "traffic-port"
    protocol            = "HTTP"
    matcher             = "200"
  }

  # Allow graceful deregistration before terminating an instance.
  deregistration_delay = 30

  tags = {
    Name = "${local.name}-backend-tg"
    Tier = "Private-App"
  }
}

# =========================================================
# HTTP LISTENER
# Forwards incoming HTTP traffic to the backend target group.
# HTTPS can be added later with an ACM certificate and domain.
# =========================================================

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.backend.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.backend.arn
  }

  tags = {
    Name = "${local.name}-http-listener"
  }
}
