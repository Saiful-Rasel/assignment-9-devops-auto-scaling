# =========================================================
# ALB SECURITY GROUP
# Public traffic enters through the Application Load Balancer.
# =========================================================

resource "aws_security_group" "alb" {
  name        = "${local.name}-alb-sg"
  description = "Allow HTTP and HTTPS traffic to public ALB"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # ALB needs outbound connectivity to backend targets.
  egress {
    description = "Outbound traffic to backend"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${local.name}-alb-sg"
    Tier = "Public"
  }
}

# =========================================================
# BACKEND SECURITY GROUP
# Only ALB can access the Node.js backend port.
# =========================================================

resource "aws_security_group" "backend" {
  name        = "${local.name}-backend-sg"
  description = "Allow backend traffic only from ALB"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "Node.js traffic from ALB"
    from_port       = var.backend_port
    to_port         = var.backend_port
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }

  # Outbound access for package installation, AWS services
  # and database connections.
  egress {
    description = "Outbound traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${local.name}-backend-sg"
    Tier = "Private-App"
  }
}

# =========================================================
# DATABASE SECURITY GROUP
# Only backend instances can connect to PostgreSQL.
# =========================================================

resource "aws_security_group" "database" {
  name        = "${local.name}-database-sg"
  description = "Allow PostgreSQL traffic only from backend"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "PostgreSQL from backend"
    from_port       = var.database_port
    to_port         = var.database_port
    protocol        = "tcp"
    security_groups = [aws_security_group.backend.id]
  }

  # No unrestricted database outbound access is required.
  # AWS security groups allow response traffic automatically.

  tags = {
    Name = "${local.name}-database-sg"
    Tier = "Private-Database"
  }
}
