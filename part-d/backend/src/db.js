const fs = require('node:fs');
const { Pool } = require('pg');

// Use the official AWS RDS CA bundle to verify the database server.
const RDS_CA_CERT_PATH =
  process.env.RDS_CA_CERT_PATH ||
  '/etc/pki/tls/certs/rds-global-bundle.pem';

// Fail fast if the certificate is missing or unreadable.
const rdsCaCertificate = fs.readFileSync(RDS_CA_CERT_PATH, 'utf8');

// Configure a PostgreSQL connection pool with verified TLS.
const pool = new Pool({
  connectionString: process.env.DATABASE_URL,

  ssl: {
    ca: rdsCaCertificate,
    rejectUnauthorized: true,
  },

  max: 20,
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 5000,
});

// Handle unexpected errors from idle connections.
pool.on('error', (err) => {
  console.error('Unexpected PostgreSQL pool error:', err.message);
});

// Check database connectivity without crashing the application.
pool.query('SELECT NOW()', (err, result) => {
  if (err) {
    console.error('Database connection failed:', err.message);
  } else {
    console.log(
      'Database connected successfully at:',
      result.rows[0].now
    );
  }
});

module.exports = {
  query: (text, params) => pool.query(text, params),
  pool,
};
