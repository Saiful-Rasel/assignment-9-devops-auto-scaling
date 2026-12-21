#!/usr/bin/env bash

################################################################################
# BMI Health Tracker - PostgreSQL Database Setup
#
# Responsibilities:
#   1. Install PostgreSQL if missing
#   2. Start and enable PostgreSQL
#   3. Create or reuse database role
#   4. Create or reuse database
#   5. Configure database privileges
#   6. Generate or preserve application environment
#   7. Run JavaScript migrations using node-pg-migrate
#   8. Test database connectivity
#   9. Optionally seed sample data
#  10. Generate backup and restore scripts
#
# Usage:
#   sudo ./database/setup-database.sh
################################################################################

set -Eeuo pipefail

# ------------------------------------------------------------------------------
# Configuration
# ------------------------------------------------------------------------------

DB_USER="bmi_user"
DB_NAME="bmidb"
DB_HOST="localhost"
DB_PORT="5432"

# Resolve paths from this script's location, not the current working directory.
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
MIGRATIONS_DIR="$SCRIPT_DIR/migrations"

ENV_FILE="$PROJECT_ROOT/.env"
ENV_EXAMPLE="$PROJECT_ROOT/.env.example"

BACKUP_SCRIPT="$SCRIPT_DIR/backup-database.sh"
RESTORE_SCRIPT="$SCRIPT_DIR/restore-database.sh"

# Use the user who invoked sudo, so Node.js dependencies and project files
# remain associated with the actual application developer.
APP_USER="${SUDO_USER:-$(stat -c '%U' "$PROJECT_ROOT")}"

APP_GROUP="$(id -gn "$APP_USER")"

# ------------------------------------------------------------------------------
# Colors and logging
# ------------------------------------------------------------------------------

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

log_header() {
    echo -e "\n${BLUE}========================================"
    echo "$1"
    echo -e "========================================${NC}"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" >&2
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

# Show the failed command and line number.
on_error() {
    local exit_code=$?
    log_error "Setup failed at line ${BASH_LINENO[0]} (exit code: $exit_code)"
    exit "$exit_code"
}

trap on_error ERR

# ------------------------------------------------------------------------------
# Root and application user checks
# ------------------------------------------------------------------------------

check_root() {
    if [[ "$EUID" -ne 0 ]]; then
        log_error "Run this script using sudo."
        echo "Example: sudo ./database/setup-database.sh"
        exit 1
    fi

    if [[ "$APP_USER" == "root" ]]; then
        log_error "Could not determine the application user."
        exit 1
    fi

    if ! id "$APP_USER" >/dev/null 2>&1; then
        log_error "Application user '$APP_USER' does not exist."
        exit 1
    fi

    log_info "Application user: $APP_USER"
    log_info "Project root: $PROJECT_ROOT"
}

# ------------------------------------------------------------------------------
# PostgreSQL installation
# ------------------------------------------------------------------------------

check_postgresql() {
    log_header "Checking PostgreSQL Installation"

    if command -v psql >/dev/null 2>&1; then
        log_success "PostgreSQL client is installed."
        psql --version
    else
        log_warning "PostgreSQL is not installed."
        return 1
    fi
}

install_postgresql() {
    log_header "Installing PostgreSQL"

    apt-get update
    apt-get install -y postgresql postgresql-contrib

    if ! command -v psql >/dev/null 2>&1; then
        log_error "PostgreSQL installation failed."
        exit 1
    fi

    log_success "PostgreSQL installed."
}

# ------------------------------------------------------------------------------
# PostgreSQL service
# ------------------------------------------------------------------------------

start_postgresql() {
    log_header "Starting PostgreSQL Service"

    systemctl enable --now postgresql

    if ! systemctl is-active --quiet postgresql; then
        log_error "PostgreSQL service is not running."
        systemctl status postgresql --no-pager || true
        exit 1
    fi

    log_success "PostgreSQL service is running."
}

# ------------------------------------------------------------------------------
# Database credentials
# ------------------------------------------------------------------------------

prompt_password() {
    local confirm="${1:-false}"

    while true; do
        read -r -s -p "Enter password for PostgreSQL user '$DB_USER': " DB_PASSWORD
        echo

        if [[ -z "$DB_PASSWORD" ]]; then
            log_error "Password cannot be empty."
            continue
        fi

        if [[ "$confirm" == "true" ]]; then
            read -r -s -p "Confirm password: " DB_PASSWORD_CONFIRM
            echo

            if [[ "$DB_PASSWORD" != "$DB_PASSWORD_CONFIRM" ]]; then
                log_error "Passwords do not match."
                continue
            fi
        fi

        break
    done

    export DB_PASSWORD
}

# ------------------------------------------------------------------------------
# Database role
# ------------------------------------------------------------------------------

create_database_user() {
    log_header "Checking PostgreSQL Database User"

    local role_exists

    role_exists="$(
        runuser -u postgres -- psql -tAc \
            "SELECT 1 FROM pg_roles WHERE rolname = '$DB_USER';"
    )"

    if [[ "$role_exists" == "1" ]]; then
        log_warning "User '$DB_USER' already exists."
        log_info "Existing user will NOT be dropped or recreated."

        # Ask for the existing password. Never silently change it.
        prompt_password false
    else
        log_info "Creating database user '$DB_USER'."

        prompt_password true

        # Pass the password as a psql variable rather than interpolating
        # untrusted input directly into SQL.
        runuser -u postgres -- psql \
            -v ON_ERROR_STOP=1 \
            -v role_name="$DB_USER" \
            -v role_password="$DB_PASSWORD" <<'SQL'
CREATE ROLE :"role_name" LOGIN PASSWORD :'role_password';
SQL

        log_success "Database user created."
    fi
}

# ------------------------------------------------------------------------------
# Database
# ------------------------------------------------------------------------------

create_database() {
    log_header "Checking PostgreSQL Database"

    local database_exists

    database_exists="$(
        runuser -u postgres -- psql -tAc \
            "SELECT 1 FROM pg_database WHERE datname = '$DB_NAME';"
    )"

    if [[ "$database_exists" == "1" ]]; then
        log_warning "Database '$DB_NAME' already exists."
        log_info "Existing database and its data will be preserved."
    else
        log_info "Creating database '$DB_NAME'."

        runuser -u postgres -- createdb \
            --owner="$DB_USER" \
            "$DB_NAME"

        log_success "Database created."
    fi

    # Grant the application role the required database and schema access.
    runuser -u postgres -- psql \
        -v ON_ERROR_STOP=1 \
        -d "$DB_NAME" <<SQL
GRANT CONNECT, TEMPORARY ON DATABASE "$DB_NAME" TO "$DB_USER";

GRANT USAGE, CREATE ON SCHEMA public TO "$DB_USER";

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA public TO "$DB_USER";

GRANT ALL PRIVILEGES ON ALL SEQUENCES IN SCHEMA public TO "$DB_USER";

ALTER DEFAULT PRIVILEGES FOR ROLE "$DB_USER"
IN SCHEMA public
GRANT ALL PRIVILEGES ON TABLES TO "$DB_USER";

ALTER DEFAULT PRIVILEGES FOR ROLE "$DB_USER"
IN SCHEMA public
GRANT ALL PRIVILEGES ON SEQUENCES TO "$DB_USER";
SQL

    log_success "Database privileges verified and granted."
}

# ------------------------------------------------------------------------------
# Environment configuration
# ------------------------------------------------------------------------------

generate_env_files() {
    log_header "Generating Environment Configuration"

    if [[ ! -f "$ENV_FILE" ]]; then
        log_info "Creating application .env file."

        # URL-encode the password so special characters do not break
        # the PostgreSQL connection URL.
        local encoded_password

        encoded_password="$(
            python3 -c \
                'import sys, urllib.parse; print(urllib.parse.quote(sys.argv[1], safe=""))' \
                "$DB_PASSWORD"
        )"

        umask 077

        cat > "$ENV_FILE" <<ENV
# Database Configuration
DB_HOST=$DB_HOST
DB_PORT=$DB_PORT
DB_NAME=$DB_NAME
DB_USER=$DB_USER
DB_PASSWORD=$DB_PASSWORD

DATABASE_URL=postgresql://$DB_USER:$encoded_password@$DB_HOST:$DB_PORT/$DB_NAME

# Application Configuration
PORT=3000
NODE_ENV=development
FRONTEND_URL=http://localhost:5173
ENV

        chown "$APP_USER:$APP_GROUP" "$ENV_FILE"
        chmod 600 "$ENV_FILE"

        log_success "Created application .env file."
    else
        log_warning "Existing .env found. It will NOT be overwritten."
    fi

    if [[ ! -f "$ENV_EXAMPLE" ]]; then
        cat > "$ENV_EXAMPLE" <<'ENV'
# Database Configuration
DB_HOST=localhost
DB_PORT=5432
DB_NAME=bmidb
DB_USER=bmi_user
DB_PASSWORD=your_password_here

DATABASE_URL=postgresql://bmi_user:your_password@localhost:5432/bmidb

# Application Configuration
PORT=3000
NODE_ENV=development
FRONTEND_URL=http://localhost:5173
ENV

        chown "$APP_USER:$APP_GROUP" "$ENV_EXAMPLE"
        chmod 644 "$ENV_EXAMPLE"

        log_success "Created .env.example."
    else
        log_info "Existing .env.example preserved."
    fi

    # Make sure the application user can read the environment file.
    chown "$APP_USER:$APP_GROUP" "$ENV_FILE"
    chmod 600 "$ENV_FILE"

    if ! grep -q '^DATABASE_URL=' "$ENV_FILE"; then
        log_error "DATABASE_URL is missing from $ENV_FILE."
        exit 1
    fi

    log_success "Environment configuration file verified."
}

# ------------------------------------------------------------------------------
# Database connection
# ------------------------------------------------------------------------------

test_database_connection() {
    log_header "Testing Database Connection"

    export PGPASSWORD="$DB_PASSWORD"

    if ! psql \
        -X \
        -v ON_ERROR_STOP=1 \
        -h "$DB_HOST" \
        -p "$DB_PORT" \
        -U "$DB_USER" \
        -d "$DB_NAME" \
        -c "SELECT current_database(), current_user, current_schema();" \
        >/dev/null; then

        log_error "Database connection failed."
        unset PGPASSWORD
        exit 1
    fi

    log_success "Database connection successful."

    unset PGPASSWORD
}

# ------------------------------------------------------------------------------
# Verify application .env connection
# ------------------------------------------------------------------------------

verify_application_env() {
    log_header "Verifying Application DATABASE_URL"

    # Use the application's own dotenv and pg packages to ensure that the
    # connection string in .env actually connects to the expected database.
    runuser -u "$APP_USER" -- env \
        PROJECT_ROOT="$PROJECT_ROOT" \
        ENV_FILE="$ENV_FILE" \
        DB_NAME="$DB_NAME" \
        DB_USER="$DB_USER" \
        bash -lc '
            cd "$PROJECT_ROOT"

            node <<'"'"'NODE'"'"'
require("dotenv").config({ path: process.env.ENV_FILE });

const { Client } = require("pg");

async function verify() {
    if (!process.env.DATABASE_URL) {
        throw new Error("DATABASE_URL is missing.");
    }

    const client = new Client({
        connectionString: process.env.DATABASE_URL,
        connectionTimeoutMillis: 5000,
    });

    try {
        await client.connect();

        const result = await client.query(`
            SELECT
                current_database() AS database,
                current_user AS username,
                current_schema() AS schema
        `);

        const row = result.rows[0];

        console.log("Database:", row.database);
        console.log("User:", row.username);
        console.log("Schema:", row.schema);

        if (
            row.database !== process.env.DB_NAME ||
            row.username !== process.env.DB_USER
        ) {
            throw new Error("DATABASE_URL points to an unexpected database or user.");
        }
    } finally {
        await client.end();
    }
}

verify().catch((error) => {
    console.error("Application database verification failed:", error.message);
    process.exit(1);
});
NODE
        ' || {
            log_error "Application .env cannot connect to the expected database."
            log_error "Check DATABASE_URL and its password in .env."
            exit 1
        }

    log_success "Application DATABASE_URL verified."
}

# ------------------------------------------------------------------------------
# JavaScript migrations
# ------------------------------------------------------------------------------

run_migrations() {
    log_header "Running Database Migrations"

    if [[ ! -d "$MIGRATIONS_DIR" ]]; then
        log_error "Migration directory not found: $MIGRATIONS_DIR"
        exit 1
    fi

    if [[ ! -x "$PROJECT_ROOT/node_modules/.bin/node-pg-migrate" ]]; then
        log_error "node-pg-migrate is not installed in the backend project."
        log_info "Install it with: npm install --save-dev node-pg-migrate"
        exit 1
    fi

    if ! find "$MIGRATIONS_DIR" -maxdepth 1 -type f -name '*.js' | grep -q .; then
        log_error "No JavaScript migration files found."
        exit 1
    fi

    log_info "Migration directory: $MIGRATIONS_DIR"

    # Execute the local migration CLI as the application user.
    # This avoids running npm/node tools as root and uses the project's
    # installed dependencies.
    runuser -u "$APP_USER" -- env \
        PROJECT_ROOT="$PROJECT_ROOT" \
        MIGRATIONS_DIR="$MIGRATIONS_DIR" \
        ENV_FILE="$ENV_FILE" \
        bash -lc '
            cd "$PROJECT_ROOT"

            ./node_modules/.bin/node-pg-migrate up \
                --migrations-dir "$MIGRATIONS_DIR" \
                --envPath "$ENV_FILE"
        '

    log_success "Pending database migrations processed."
}

# ------------------------------------------------------------------------------
# Optional sample data
# ------------------------------------------------------------------------------

seed_sample_data() {
    log_header "Optional Sample Data"

    read -r -p "Do you want to insert sample measurements? (y/n): " answer

    if [[ ! "$answer" =~ ^[Yy]$ ]]; then
        log_info "Sample data skipped."
        return 0
    fi

    export PGPASSWORD="$DB_PASSWORD"

    # Avoid inserting the same sample rows every time the setup script runs.
    local existing_count

    existing_count="$(
        psql -X -v ON_ERROR_STOP=1 \
            -h "$DB_HOST" -p "$DB_PORT" \
            -U "$DB_USER" -d "$DB_NAME" \
            -tAc "SELECT COUNT(*) FROM public.measurements;"
    )"

    if [[ "$existing_count" -gt 0 ]]; then
        log_warning "Measurements table already contains data."
        log_info "Sample data insertion skipped to avoid duplicates."
        unset PGPASSWORD
        return 0
    fi

    log_info "Inserting sample BMI measurements."

    psql -X -v ON_ERROR_STOP=1 \
        -h "$DB_HOST" -p "$DB_PORT" \
        -U "$DB_USER" -d "$DB_NAME" <<'SQL'
INSERT INTO public.measurements (
    weight_kg,
    height_cm,
    age,
    sex,
    activity_level,
    bmi,
    bmi_category,
    bmr,
    daily_calories,
    measurement_date,
    created_at
)
VALUES
(
    70.50, 175, 25, 'male', 'moderate',
    23.0, 'Normal', 1652, 2561,
    CURRENT_DATE - INTERVAL '10 days',
    NOW() - INTERVAL '10 days'
),
(
    65.20, 162, 30, 'female', 'moderate',
    24.8, 'Normal', 1423, 2205,
    CURRENT_DATE - INTERVAL '9 days',
    NOW() - INTERVAL '9 days'
),
(
    85.00, 180, 35, 'male', 'moderate',
    26.2, 'Overweight', 1805, 2798,
    CURRENT_DATE - INTERVAL '8 days',
    NOW() - INTERVAL '8 days'
),
(
    58.50, 155, 22, 'female', 'moderate',
    24.3, 'Normal', 1283, 1989,
    CURRENT_DATE - INTERVAL '7 days',
    NOW() - INTERVAL '7 days'
),
(
    92.30, 185, 40, 'male', 'moderate',
    27.0, 'Overweight', 1884, 2920,
    CURRENT_DATE - INTERVAL '6 days',
    NOW() - INTERVAL '6 days'
),
(
    72.00, 168, 28, 'female', 'moderate',
    25.5, 'Overweight', 1469, 2277,
    CURRENT_DATE - INTERVAL '5 days',
    NOW() - INTERVAL '5 days'
),
(
    68.50, 172, 26, 'male', 'moderate',
    23.2, 'Normal', 1635, 2534,
    CURRENT_DATE - INTERVAL '4 days',
    NOW() - INTERVAL '4 days'
),
(
    61.00, 160, 24, 'female', 'moderate',
    23.8, 'Normal', 1329, 2060,
    CURRENT_DATE - INTERVAL '3 days',
    NOW() - INTERVAL '3 days'
),
(
    78.50, 178, 32, 'male', 'moderate',
    24.8, 'Normal', 1743, 2702,
    CURRENT_DATE - INTERVAL '2 days',
    NOW() - INTERVAL '2 days'
),
(
    55.00, 158, 21, 'female', 'moderate',
    22.0, 'Normal', 1272, 1972,
    CURRENT_DATE - INTERVAL '1 day',
    NOW() - INTERVAL '1 day'
);

SELECT COUNT(*) AS total_measurements
FROM public.measurements;
SQL

    unset PGPASSWORD

    log_success "Sample measurements inserted."
}

# ------------------------------------------------------------------------------
# Generate backup script
# ------------------------------------------------------------------------------

create_backup_script() {
    log_header "Creating Database Backup Script"

    cat > "$BACKUP_SCRIPT" <<'BACKUP_EOF'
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
BACKUP_EOF

    chown "$APP_USER:$APP_GROUP" "$BACKUP_SCRIPT"
    chmod 700 "$BACKUP_SCRIPT"

    log_success "Backup script created: $BACKUP_SCRIPT"
}

# ------------------------------------------------------------------------------
# Generate restore script
# ------------------------------------------------------------------------------

create_restore_script() {
    log_header "Creating Database Restore Script"

    cat > "$RESTORE_SCRIPT" <<'RESTORE_EOF'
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
RESTORE_EOF

    chown "$APP_USER:$APP_GROUP" "$RESTORE_SCRIPT"
    chmod 700 "$RESTORE_SCRIPT"

    log_success "Restore script created: $RESTORE_SCRIPT"
}

# ------------------------------------------------------------------------------
# Final verification
# ------------------------------------------------------------------------------

final_verification() {
    log_header "Final Database Verification"

    export PGPASSWORD="$DB_PASSWORD"

    psql -X -v ON_ERROR_STOP=1 \
        -h "$DB_HOST" -p "$DB_PORT" \
        -U "$DB_USER" -d "$DB_NAME" <<'SQL'
SELECT
    current_database() AS database,
    current_user AS username,
    current_schema() AS schema;

SELECT
    table_name
FROM information_schema.tables
WHERE table_schema = 'public'
  AND table_type = 'BASE TABLE'
ORDER BY table_name;

SELECT
    COUNT(*) AS total_measurements
FROM public.measurements;

SELECT
    name,
    run_on
FROM public.pgmigrations
ORDER BY run_on;
SQL

    unset PGPASSWORD

    log_success "Final database verification completed."
}

# ------------------------------------------------------------------------------
# Summary
# ------------------------------------------------------------------------------

display_summary() {
    log_header "Database Setup Completed"

    echo
    log_success "PostgreSQL service is running."
    log_success "Database user is available."
    log_success "Database is available."
    log_success "Application environment is verified."
    log_success "Pending migrations processed."
    log_success "Database connection tested."
    log_success "Backup and restore scripts generated."

    echo
    log_info "Database details:"
    echo "  Host:       $DB_HOST"
    echo "  Port:       $DB_PORT"
    echo "  Database:   $DB_NAME"
    echo "  User:       $DB_USER"
    echo "  Schema:     public"

    echo
    log_info "Project files:"
    echo "  Environment: $ENV_FILE"
    echo "  Migrations:  $MIGRATIONS_DIR"
    echo "  Backup:      $BACKUP_SCRIPT"
    echo "  Restore:     $RESTORE_SCRIPT"

    echo
    log_info "Useful commands:"
    echo "  PostgreSQL status: sudo systemctl status postgresql"
    echo "  Database tables:   sudo -u postgres psql -d $DB_NAME -c '\\dt'"
    echo "  Backup:            $BACKUP_SCRIPT"
    echo "  Restore:           $RESTORE_SCRIPT <backup.dump>"

    echo
    log_warning "Never commit .env or database backups to Git."
    log_warning "Keep database backups outside the application server in production."
}

# ------------------------------------------------------------------------------
# Main
# ------------------------------------------------------------------------------

main() {
    log_header "BMI Health Tracker - Database Setup"

    echo "This script will configure PostgreSQL for the BMI backend."
    echo "Existing database and user will be preserved."
    echo "No existing database will be dropped automatically."
    echo

    read -r -p "Continue? (y/n): " answer

    if [[ ! "$answer" =~ ^[Yy]$ ]]; then
        log_warning "Setup cancelled."
        exit 0
    fi

    check_root

    # 1. PostgreSQL installation and service.
    if ! check_postgresql; then
        install_postgresql
    fi

    start_postgresql

    # 2. Database role and database.
    create_database_user
    create_database

    # 3. Application configuration.
    generate_env_files

    # 4. Test the password supplied for the database role.
    test_database_connection

    # 5. Verify that the application's DATABASE_URL is correct.
    verify_application_env

    # 6. Apply pending JavaScript migrations.
    run_migrations

    # 7. Verify connectivity after migrations.
    test_database_connection

    # 8. Optional sample data.
    seed_sample_data

    # 9. Generate operational scripts.
    create_backup_script
    create_restore_script

    # 10. Verify final state.
    final_verification

    # 11. Summary.
    display_summary

    log_success "All database setup steps completed successfully."
}

main "$@"
