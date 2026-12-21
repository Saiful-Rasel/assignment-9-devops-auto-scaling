
#!/bin/bash
set -Eeuo pipefail

APP_DIR="/opt/bmi-backend/current"
LOG_DIR="/var/log/bmi-backend"
CONFIG_DIR="/etc/bmi-backend"

echo "Preparing deployment directories..."

mkdir -p "${APP_DIR}"
mkdir -p "${LOG_DIR}"
mkdir -p "${CONFIG_DIR}"

chown -R ec2-user:ec2-user /opt/bmi-backend
chown -R ec2-user:ec2-user "${LOG_DIR}"

chmod 750 "${CONFIG_DIR}"

echo "Directory preparation completed."
