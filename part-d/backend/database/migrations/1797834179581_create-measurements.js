
/**
 * Initial schema migration for BMI measurements.
 *
 * up()   creates the table and its index.
 * down() removes them during rollback.
 */

export const shorthands = undefined;

export const up = (pgm) => {
  // Create the measurements table used by all three API routes.
  pgm.createTable('measurements', {
    id: {
      type: 'BIGSERIAL',
      primaryKey: true,
    },
    weight_kg: {
      type: 'NUMERIC(5,2)',
      notNull: true,
      check: 'weight_kg > 0',
    },
    height_cm: {
      type: 'NUMERIC(5,2)',
      notNull: true,
      check: 'height_cm > 0',
    },
    age: {
      type: 'SMALLINT',
      notNull: true,
      check: 'age > 0',
    },
    sex: {
      type: 'VARCHAR(10)',
      notNull: true,
      check: "sex IN ('male', 'female')",
    },
    activity_level: {
      type: 'VARCHAR(20)',
      notNull: true,
      check: "activity_level IN ('sedentary', 'light', 'moderate', 'active', 'very_active')",
    },
    bmi: {
      type: 'NUMERIC(4,1)',
      notNull: true,
      check: 'bmi > 0',
    },
    bmi_category: {
      type: 'VARCHAR(20)',
      notNull: true,
      check: "bmi_category IN ('Underweight', 'Normal', 'Overweight', 'Obese')",
    },
    bmr: {
      type: 'INTEGER',
      notNull: true,
      check: 'bmr > 0',
    },
    daily_calories: {
      type: 'INTEGER',
      notNull: true,
      check: 'daily_calories > 0',
    },
    measurement_date: {
      type: 'DATE',
      notNull: true,
      default: pgm.func('CURRENT_DATE'),
    },
    created_at: {
      type: 'TIMESTAMPTZ',
      notNull: true,
      default: pgm.func('NOW()'),
    },
  });

  // Supports date-based filtering and measurement history ordering.
  pgm.createIndex(
    'measurements',
    ['measurement_date', 'created_at'],
    { name: 'idx_measurements_date_created' }
  );
};

export const down = (pgm) => {
  // Rollback removes the table and its dependent index.
  pgm.dropTable('measurements');
};

