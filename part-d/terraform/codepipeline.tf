# ------------------------------------------------------------
# Backend CI/CD Pipeline
# GitHub -> CodeBuild -> CodeDeploy -> Backend ASG
# ------------------------------------------------------------

resource "aws_codepipeline" "backend" {
  name           = "${local.name}-backend-pipeline"
  role_arn       = aws_iam_role.codepipeline.arn
  pipeline_type  = "V1"
  execution_mode = "SUPERSEDED"

  artifact_store {
    location = aws_s3_bucket.artifacts.bucket
    type     = "S3"
  }

  # Stage 1: Pull source code from GitHub.
  stage {
    name = "Source"

    action {
      name             = "GitHub_Source"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeStarSourceConnection"
      version          = "1"
      output_artifacts = ["SourceArtifact"]

      configuration = {
        ConnectionArn        = "arn:aws:codestar-connections:ap-south-1:949502931402:connection/3305a397-9a2c-4c3f-8521-58ebd9407d0d"
        FullRepositoryId     = "Saiful-Rasel/assignment-9-devops-auto-scaling"
        BranchName           = "main"
        DetectChanges        = "true"
        OutputArtifactFormat = "CODE_ZIP"
      }
    }
  }

  # Stage 2: Build and package the backend application.
  stage {
    name = "Build"

    action {
      name             = "Backend_Build"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      version          = "1"
      input_artifacts  = ["SourceArtifact"]
      output_artifacts = ["BuildArtifact"]

      configuration = {
        ProjectName = aws_codebuild_project.backend.name
      }
    }
  }

  # Stage 3: Deploy the build artifact to the backend ASG.
  stage {
    name = "Deploy"

    action {
      name            = "Backend_Deploy"
      category        = "Deploy"
      owner           = "AWS"
      provider        = "CodeDeploy"
      version         = "1"
      input_artifacts = ["BuildArtifact"]

      configuration = {
        ApplicationName     = aws_codedeploy_app.backend.name
        DeploymentGroupName = aws_codedeploy_deployment_group.backend.deployment_group_name
      }
    }
  }

  tags = merge(local.common_tags, {
    Name = "${local.name}-backend-pipeline"
    Tier = "CI-CD"
  })

  # Ensure the pipeline role has its permissions before creation.
  depends_on = [
    aws_iam_role_policy.codepipeline
  ]
}
