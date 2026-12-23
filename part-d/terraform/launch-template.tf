# =========================================================
# BACKEND EC2 LAUNCH TEMPLATE
# Reusable EC2 configuration for Backend Auto Scaling Group.
# =========================================================

resource "aws_launch_template" "backend" {
  name        = "${local.name}-backend-lt"
  description = "Launch template for BMI backend ASG"

  # Dynamically discover the latest Amazon Linux 2023 AMI.
  image_id      = data.aws_ssm_parameter.amazon_linux_2023.value
  instance_type = var.backend_instance_type

  # Attach the EC2 IAM role through its instance profile.
  iam_instance_profile {
    name = aws_iam_instance_profile.backend.name
  }

  # Backend instances must not accept public inbound traffic.
  vpc_security_group_ids = [
    aws_security_group.backend.id
  ]

  # Require IMDSv2 to protect instance metadata access.
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  # Encrypted root EBS volume.
  block_device_mappings {
    device_name = "/dev/xvda"

    ebs {
      volume_size           = 20
      volume_type           = "gp3"
      encrypted             = true
      delete_on_termination = true
    }
  }


  # Install runtime dependencies and CodeDeploy agent at boot.
  user_data = base64encode(<<-USERDATA
    #!/bin/bash
    set -Eeuo pipefail

    # Keep all bootstrap output for troubleshooting.
    exec > >(tee -a /var/log/backend-bootstrap.log) 2>&1

    echo "Starting backend EC2 bootstrap..."

    # Do not install curl: Amazon Linux 2023 already provides curl-minimal.
    # Install Node.js 20 and its matching npm package.
    dnf install -y wget nodejs20 nodejs20-npm

    # Verify the required runtime before continuing.
    node --version
    npm --version

    # Install PM2 for the backend application.
    npm install --global pm2
    pm2 --version

    # Install the current CodeDeploy agent v2 for this AWS region.
    cd /tmp
    wget -O codedeploy-install \
      "https://aws-codedeploy-${var.aws_region}.s3.${var.aws_region}.amazonaws.com/latestv2/install"

    chmod +x codedeploy-install
    ./codedeploy-install auto

    # Start the agent now and enable it after reboot.
    systemctl enable --now codedeploy-agent

    # Fail bootstrap if the agent is not running.
    systemctl is-active --quiet codedeploy-agent

    echo "Backend EC2 bootstrap completed successfully."
  USERDATA
  )


  # Tags automatically applied to launched instances.
  tag_specifications {
    resource_type = "instance"

    tags = {
      Name = "${local.name}-backend"
      Tier = "Private-App"
    }
  }

  tag_specifications {
    resource_type = "volume"

    tags = {
      Name = "${local.name}-backend-volume"
    }
  }

  update_default_version = true

  tags = {
    Name = "${local.name}-backend-lt"
  }
}
