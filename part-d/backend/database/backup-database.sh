#!/usr/bin/env bash

set -Eeuo pipefail

DB_USER="bmi_user"
DB_NAME="bmidb"
DB_HOST="localhost"
DB_PORT="5432"

BACKUP_DIR="$HOME/bmi_backups"
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
BACKUP_FILE="$BACKUP_DIR/${DB_NAME}_${TIMESTAMP}.dump"

mkdir -p "$BACKUP_DIR"
chmod 700 "$BACKUP_DIR"

read -r -s -p "Enter PostgreSQL password for $DB_USER: " DB_PASSWORD
echo

export PGPASSWORD="$DB_PASSWORD"
trap 'unset PGPASSWORD' EXIT

echo "Creating PostgreSQL custom-format backup..."

pg_dump \
    --host="$DB_HOST" \
    --port="$DB_PORT" \
    --username="$DB_USER" \
    --dbname="$DB_NAME" \
    --format=custom \
    --no-owner \
    --file="$BACKUP_FILE"

chmod 600 "$BACKUP_FILE"

echo "Backup created: $BACKUP_FILE"

# Keep the seven most recent backup files.
mapfile -t BACKUPS < <(
    find "$BACKUP_DIR" -maxdepth 1 -type f -name 'bmidb_*.dump' \
        -printf '%T@ %p\n' | sort -rn | awk '{print $2}'
)

for ((i = 7; i < ${#BACKUPS[@]}; i++)); do
    rm -f -- "${BACKUPS[$i]}"
done

echo "Backup completed successfully."
