
#!/bin/bash
set -Eeuo pipefail

HEALTH_URL="http://127.0.0.1:3000/health"
MAX_ATTEMPTS=30
SLEEP_SECONDS=5

echo "Validating backend health..."

for attempt in $(seq 1 "${MAX_ATTEMPTS}"); do
  if curl --fail --silent --show-error "${HEALTH_URL}" >/dev/null; then
    echo "Backend health check passed."
    exit 0
  fi

  echo "Health check attempt ${attempt}/${MAX_ATTEMPTS} failed."
  sleep "${SLEEP_SECONDS}"
done

echo "Backend failed health validation." >&2

# Show recent PM2 logs, but do not print environment variables.
runuser -u ec2-user -- env HOME=/home/ec2-user pm2 logs bmi-backend --lines 30 --nostream || true

exit 1
