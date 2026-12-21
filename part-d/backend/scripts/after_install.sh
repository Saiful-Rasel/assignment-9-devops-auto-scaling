
#!/bin/bash
set -Eeuo pipefail

APP_DIR="/opt/bmi-backend/current"

echo "Installing production dependencies..."

cd "${APP_DIR}"

test -f package.json
test -f package-lock.json

# Install only runtime dependencies on the EC2 instance.
npm ci --omit=dev --no-audit --no-fund

chown -R ec2-user:ec2-user "${APP_DIR}"

echo "Dependency installation completed."
