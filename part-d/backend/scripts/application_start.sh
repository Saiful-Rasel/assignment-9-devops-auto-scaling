
#!/bin/bash
set -Eeuo pipefail

APP_DIR="/opt/bmi-backend/current"
CONFIG_DIR="/etc/bmi-backend"
ENV_FILE="${CONFIG_DIR}/backend.env"
SECRET_ARN="REPLACE_WITH_TERRAFORM_SECRET_ARN"

echo "Starting backend application..."

# Fail if bootstrap dependencies or deployment files are missing.
command -v aws >/dev/null 2>&1
command -v jq >/dev/null 2>&1
command -v pm2 >/dev/null 2>&1

test -f "${APP_DIR}/ecosystem.config.js"

# Fetch the RDS-managed secret without printing its contents.
SECRET_JSON="$(aws secretsmanager get-secret-value \
  --secret-id "${SECRET_ARN}" \
  --query SecretString \
  --output text \
  --region ap-south-1)"

# Extract credentials into shell variables.
DB_HOST="$(jq -r '.host' <<< "${SECRET_JSON}")"
DB_PORT="$(jq -r '.port' <<< "${SECRET_JSON}")"
DB_NAME="$(jq -r '.dbname' <<< "${SECRET_JSON}")"
DB_USER="$(jq -r '.username' <<< "${SECRET_JSON}")"
DB_PASSWORD="$(jq -r '.password' <<< "${SECRET_JSON}")"

unset SECRET_JSON

# Validate required values before writing the configuration.
for value in DB_HOST DB_PORT DB_NAME DB_USER DB_PASSWORD; do
  if [[ -z "${!value}" || "${!value}" == "null" ]]; then
    echo "Missing required database secret field: ${value}" >&2
    exit 1
  fi
done

# Write a protected environment file without logging credentials.
umask 077
cat > "${ENV_FILE}" <<EOF
DB_HOST=${DB_HOST}
DB_PORT=${DB_PORT}
DB_NAME=${DB_NAME}
DB_USER=${DB_USER}
DB_PASSWORD=${DB_PASSWORD}
NODE_ENV=production
PORT=3000
EOF

chmod 600 "${ENV_FILE}"
chown root:root "${ENV_FILE}"

unset DB_PASSWORD

# Start the application as ec2-user, not root.
cd "${APP_DIR}"

runuser -u ec2-user -- env \
  HOME=/home/ec2-user \
  pm2 startOrReload ecosystem.config.js --update-env

runuser -u ec2-user -- env HOME=/home/ec2-user pm2 save

echo "Backend application start command completed."
