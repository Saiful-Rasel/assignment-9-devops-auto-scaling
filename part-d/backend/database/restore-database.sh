#!/usr/bin/env bash

set -Eeuo pipefail

DB_USER="bmi_user"
DB_NAME="bmidb"
DB_HOST="localhost"
DB_PORT="5432"

if [[ $# -ne 1 ]]; then
    echo "Usage: $0 <backup_file.dump>"
    echo
    echo "Available backups:"
    ls -lh "$HOME"/bmi_backups/*.dump 2>/dev/null || true
    exit 1
fi

BACKUP_FILE="$(realpath "$1")"

if [[ ! -f "$BACKUP_FILE" ]]; then
    echo "ERROR: Backup file not found: $BACKUP_FILE" >&2
    exit 1
fi

echo "WARNING: Restoring a backup can replace existing database objects."
read -r -p "Continue? Type RESTORE to confirm: " CONFIRM

if [[ "$CONFIRM" != "RESTORE" ]]; then
    echo "Restore cancelled."
    exit 1
fi

read -r -s -p "Enter PostgreSQL password for $DB_USER: " DB_PASSWORD
echo

export PGPASSWORD="$DB_PASSWORD"
trap 'unset PGPASSWORD' EXIT

echo "Starting database restore..."

pg_restore \
    --host="$DB_HOST" \
    --port="$DB_PORT" \
    --username="$DB_USER" \
    --dbname="$DB_NAME" \
    --no-owner \
    --clean \
    --if-exists \
    --exit-on-error \
    "$BACKUP_FILE"

echo "Database restore completed successfully."
