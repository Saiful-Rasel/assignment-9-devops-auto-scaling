#!/bin/bash
set -Eeuo pipefail

APP_DIR="/opt/bmi-backend/current"
CONFIG_DIR="/etc/bmi-backend"
ENV_FILE="${CONFIG_DIR}/backend.env"
REGION="ap-south-1"
PARAM_PREFIX="/bmi-backend-cicd-dev/database"

echo "Starting backend application..."

# Verify required runtime dependencies.
for command_name in aws jq node pm2 runuser; do
  command -v "${command_name}" >/dev/null 2>&1 || {
    echo "Missing required command: ${command_name}" >&2
    exit 1
  }
done

test -f "${APP_DIR}/ecosystem.config.js"

# Read non-sensitive database metadata from Parameter Store.
get_parameter() {
  aws ssm get-parameter \
    --name "${PARAM_PREFIX}/$1" \
    --query 'Parameter.Value' \
    --output text \
    --region "${REGION}"
}

DB_HOST="$(get_parameter host)"
DB_PORT="$(get_parameter port)"
DB_NAME="$(get_parameter name)"
SECRET_ARN="$(get_parameter secret-arn)"

# Validate metadata before retrieving credentials.
for variable_name in DB_HOST DB_PORT DB_NAME SECRET_ARN; do
  if [[ -z "${!variable_name}" || "${!variable_name}" == "None" ]]; then
    echo "Missing required database parameter: ${variable_name}" >&2
    exit 1
  fi
done

# Retrieve the RDS-managed credentials without printing the secret.
SECRET_JSON="$(aws secretsmanager get-secret-value \
  --secret-id "${SECRET_ARN}" \
  --query 'SecretString' \
  --output text \
  --region "${REGION}")"

DB_USER="$(jq -er '.username' <<< "${SECRET_JSON}")"
DB_PASSWORD="$(jq -er '.password' <<< "${SECRET_JSON}")"

unset SECRET_JSON

# URL-encode username and password to handle special characters safely.
DATABASE_URL="$(
  DB_USER="${DB_USER}" \
  DB_PASSWORD="${DB_PASSWORD}" \
  DB_HOST="${DB_HOST}" \
  DB_PORT="${DB_PORT}" \
  DB_NAME="${DB_NAME}" \
  node <<'NODE'
const encode = encodeURIComponent;

const {
  DB_USER,
  DB_PASSWORD,
  DB_HOST,
  DB_PORT,
  DB_NAME,
} = process.env;

console.log(
  `postgresql://${encode(DB_USER)}:${encode(DB_PASSWORD)}@${DB_HOST}:${DB_PORT}/${encode(DB_NAME)}`
);
NODE
)"

unset DB_USER DB_PASSWORD

# Store the connection string in a protected file owned by the app user.
install -d -o ec2-user -g ec2-user -m 700 "${CONFIG_DIR}"

umask 077
printf 'DATABASE_URL=%q\n' "${DATABASE_URL}" > "${ENV_FILE}"
printf 'NODE_ENV=production\nPORT=3000\n' >> "${ENV_FILE}"

chown ec2-user:ec2-user "${ENV_FILE}"
chmod 600 "${ENV_FILE}"

unset DATABASE_URL

# Load the protected environment file and start PM2 as ec2-user.
cd "${APP_DIR}"

runuser -u ec2-user -- bash -c '
  set -Eeuo pipefail
  set -a
  source /etc/bmi-backend/backend.env
  set +a

  export HOME=/home/ec2-user

  # Run database migrations before starting the application.
  echo "Running database migrations..."
  node scripts/migrate.js

  pm2 startOrReload ecosystem.config.js --env production --update-env
  pm2 save

  unset DATABASE_URL
'

echo "Backend application start command completed."
