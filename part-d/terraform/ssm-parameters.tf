# =========================================================
# SSM PARAMETER STORE
# Store non-sensitive RDS connection metadata.
# Database credentials remain managed by AWS Secrets Manager.
# =========================================================

resource "aws_ssm_parameter" "database_host" {
  name        = "/${local.name}/database/host"
  description = "RDS PostgreSQL endpoint hostname for ${local.name}"
  type        = "String"
  value       = aws_db_instance.backend.address

  tags = local.common_tags
}

resource "aws_ssm_parameter" "database_port" {
  name        = "/${local.name}/database/port"
  description = "RDS PostgreSQL port for ${local.name}"
  type        = "String"
  value       = tostring(aws_db_instance.backend.port)

  tags = local.common_tags
}

resource "aws_ssm_parameter" "database_name" {
  name        = "/${local.name}/database/name"
  description = "Application database name for ${local.name}"
  type        = "String"
  value       = aws_db_instance.backend.db_name

  tags = local.common_tags
}

# Store the Secrets Manager ARN, not the database credentials.
resource "aws_ssm_parameter" "database_secret_arn" {
  name        = "/${local.name}/database/secret-arn"
  description = "RDS-managed database secret ARN for ${local.name}"
  type        = "String"
  value       = aws_db_instance.backend.master_user_secret[0].secret_arn

  tags = local.common_tags
}

# Allow backend EC2 instances to read only this application's DB parameters.
resource "aws_iam_role_policy" "backend_ssm_parameters" {
  name = "${local.name}-backend-ssm-parameters-policy"
  role = aws_iam_role.backend_ec2.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid    = "ReadDatabaseConnectionParameters"
      Effect = "Allow"
      Action = [
        "ssm:GetParameter",
        "ssm:GetParameters"
      ]
      Resource = "arn:aws:ssm:${var.aws_region}:${data.aws_caller_identity.current.account_id}:parameter/${local.name}/database/*"
    }]
  })
}
