
#!/bin/bash
set -Eeuo pipefail

APP_NAME="bmi-backend"

echo "Stopping old application: ${APP_NAME}"

if id ec2-user >/dev/null 2>&1; then
  # Stop only this application; do not kill unrelated PM2 processes.
  runuser -u ec2-user -- pm2 stop "${APP_NAME}" || true
  runuser -u ec2-user -- pm2 delete "${APP_NAME}" || true
fi

echo "Application stop completed."
