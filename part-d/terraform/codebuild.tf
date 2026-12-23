# =========================================================
# AWS CODEBUILD PROJECT
# =========================================================

resource "aws_codebuild_project" "backend" {
  name         = "${local.name}-backend-build"
  description  = "Build BMI backend application for CodeDeploy"
  service_role = aws_iam_role.codebuild.arn

  # CodePipeline will provide the source repository artifact.
  source {
    type      = "CODEPIPELINE"
    buildspec = "part-d/backend/buildspec.yml"
  }

  # CodePipeline will receive the build output artifact.
  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type                = "BUILD_GENERAL1_SMALL"
    image                       = "aws/codebuild/standard:7.0"
    type                        = "LINUX_CONTAINER"
    image_pull_credentials_type = "CODEBUILD"
    privileged_mode             = false
  }

  # Keep build logs in CloudWatch for debugging.
  logs_config {
    cloudwatch_logs {
      status     = "ENABLED"
      group_name = "/aws/codebuild/${local.name}-backend-build"
    }
  }

  tags = merge(local.common_tags, {
    Name = "${local.name}-backend-build"
    Tier = "CI-CD"
  })

  depends_on = [
    aws_iam_role_policy.codebuild
  ]
}
