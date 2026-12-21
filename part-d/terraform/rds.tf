# =========================================================
# RDS DB SUBNET GROUP
# RDS must be placed in private database subnets.
# =========================================================

resource "aws_db_subnet_group" "backend" {
  name        = "${local.name}-db-subnet-group"
  description = "Private database subnets for BMI PostgreSQL"

  # Include database subnets across the configured AZs.
  subnet_ids = aws_subnet.database[*].id

  tags = {
    Name = "${local.name}-db-subnet-group"
    Tier = "Private-Database"
  }
}

# =========================================================
# RDS POSTGRESQL INSTANCE
# =========================================================

resource "aws_db_instance" "backend" {
  identifier = "${local.name}-postgres"

  engine         = "postgres"
  engine_version = "16"
  instance_class = var.database_instance_class

  db_name  = var.database_name
  username = var.database_username

  # AWS generates and manages the master password in Secrets Manager.
  manage_master_user_password = true

  allocated_storage     = var.database_allocated_storage
  max_allocated_storage = var.database_max_allocated_storage
  storage_type          = "gp3"
  storage_encrypted     = true

  port = var.database_port

  # Place RDS only in private database subnets.
  db_subnet_group_name   = aws_db_subnet_group.backend.name
  vpc_security_group_ids = [aws_security_group.database.id]
  publicly_accessible    = false

  # Cost-conscious lab configuration.
  multi_az = var.database_multi_az

  # Backup and maintenance configuration.
  backup_retention_period = var.database_backup_retention_period
  backup_window           = "18:00-18:30"
  maintenance_window      = "sun:19:00-sun:19:30"

  auto_minor_version_upgrade = true
  apply_immediately          = false

  # Keep deletion behavior explicit for this disposable lab.
  deletion_protection = false
  skip_final_snapshot = true

  copy_tags_to_snapshot = true

  tags = {
    Name = "${local.name}-postgres"
    Tier = "Private-Database"
  }
}
