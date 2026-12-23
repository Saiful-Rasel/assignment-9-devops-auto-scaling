'use strict';

const fs = require('node:fs');
const path = require('node:path');
const db = require('../src/db');

const MIGRATIONS_DIR = path.join(__dirname, '../migrations');

// Shared lock keys prevent concurrent migrations across EC2 instances.
const LOCK_KEY_1 = 2026;
const LOCK_KEY_2 = 1001;

async function runMigrations() {
  const client = await db.pool.connect();
  let lockAcquired = false;

  try {
    console.log('Acquiring PostgreSQL migration lock...');

    await client.query(
      'SELECT pg_advisory_lock($1, $2)',
      [LOCK_KEY_1, LOCK_KEY_2]
    );

    lockAcquired = true;

    await client.query(`
      CREATE TABLE IF NOT EXISTS public.schema_migrations (
        version VARCHAR(255) PRIMARY KEY,
        applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
      )
    `);

    const files = fs.readdirSync(MIGRATIONS_DIR)
      .filter((file) => /^\d+.*\.sql$/.test(file))
      .sort();

    if (files.length === 0) {
      throw new Error('No SQL migration files found.');
    }

    for (const file of files) {
      const existing = await client.query(
        'SELECT 1 FROM public.schema_migrations WHERE version = $1',
        [file]
      );

      if (existing.rowCount > 0) {
        console.log(`Skipping applied migration: ${file}`);
        continue;
      }

      const sql = fs.readFileSync(
        path.join(MIGRATIONS_DIR, file),
        'utf8'
      );

      if (!sql.trim()) {
        throw new Error(`Migration file is empty: ${file}`);
      }

      console.log(`Applying migration: ${file}`);

      await client.query('BEGIN');

      try {
        await client.query(sql);

        await client.query(
          'INSERT INTO public.schema_migrations (version) VALUES ($1)',
          [file]
        );

        await client.query('COMMIT');
        console.log(`Migration successful: ${file}`);
      } catch (error) {
        await client.query('ROLLBACK');
        throw error;
      }
    }

    console.log('All migrations completed successfully.');
  } finally {
    try {
      if (lockAcquired) {
        await client.query(
          'SELECT pg_advisory_unlock($1, $2)',
          [LOCK_KEY_1, LOCK_KEY_2]
        );
      }
    } finally {
      client.release();
    }
  }
}

runMigrations()
  .then(async () => {
    await db.pool.end();
  })
  .catch(async (error) => {
    console.error('Migration failed:', error.message);
    await db.pool.end();
    process.exitCode = 1;
  });
