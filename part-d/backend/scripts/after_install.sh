#!/bin/bash
set -Eeuo pipefail

APP_DIR="/opt/bmi-backend/current"
RDS_CA_DIR="/etc/pki/tls/certs"
RDS_CA_FILE="${RDS_CA_DIR}/rds-global-bundle.pem"
RDS_CA_URL="https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem"

echo "Installing RDS CA certificate..."

# Ensure the system certificate directory exists.
install -d -m 755 "${RDS_CA_DIR}"

# Download the official AWS RDS CA bundle to a temporary file.
TEMP_CA_FILE="$(mktemp "${RDS_CA_DIR}/rds-global-bundle.XXXXXX")"
trap 'rm -f "${TEMP_CA_FILE}"' EXIT

curl \
  --fail \
  --silent \
  --show-error \
  --location \
  --retry 3 \
  --connect-timeout 10 \
  --max-time 60 \
  "${RDS_CA_URL}" \
  --output "${TEMP_CA_FILE}"

# Do not install an empty or invalid certificate bundle.
test -s "${TEMP_CA_FILE}"
grep -q "BEGIN CERTIFICATE" "${TEMP_CA_FILE}"

# Atomically replace the certificate bundle.
install -o root -g root -m 644 \
  "${TEMP_CA_FILE}" "${RDS_CA_FILE}"

echo "RDS CA certificate installed successfully."

echo "Installing production dependencies..."

cd "${APP_DIR}"

test -f package.json
test -f package-lock.json

# Install only runtime dependencies on the EC2 instance.
npm ci --omit=dev --no-audit --no-fund

chown -R ec2-user:ec2-user "${APP_DIR}"

echo "Dependency installation completed."
