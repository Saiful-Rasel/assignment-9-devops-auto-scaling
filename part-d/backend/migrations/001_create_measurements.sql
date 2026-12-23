CREATE TABLE public.measurements (
    id BIGSERIAL PRIMARY KEY,
    weight_kg NUMERIC(5,2) NOT NULL,
    height_cm NUMERIC(5,2) NOT NULL,
    age SMALLINT NOT NULL,
    sex VARCHAR(10) NOT NULL,
    activity_level VARCHAR(20) NOT NULL,
    bmi NUMERIC(4,1) NOT NULL,
    bmi_category VARCHAR(20) NOT NULL,
    bmr INTEGER NOT NULL,
    daily_calories INTEGER NOT NULL,
    measurement_date DATE NOT NULL DEFAULT CURRENT_DATE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT measurements_weight_kg_check CHECK (weight_kg > 0),
    CONSTRAINT measurements_height_cm_check CHECK (height_cm > 0),
    CONSTRAINT measurements_age_check CHECK (age > 0),
    CONSTRAINT measurements_sex_check CHECK (sex IN ('male', 'female')),
    CONSTRAINT measurements_activity_level_check
        CHECK (activity_level IN ('sedentary', 'light', 'moderate', 'active', 'very_active')),
    CONSTRAINT measurements_bmi_check CHECK (bmi > 0),
    CONSTRAINT measurements_bmi_category_check
        CHECK (bmi_category IN ('Underweight', 'Normal', 'Overweight', 'Obese')),
    CONSTRAINT measurements_bmr_check CHECK (bmr > 0),
    CONSTRAINT measurements_daily_calories_check CHECK (daily_calories > 0)
);

CREATE INDEX idx_measurements_date_created
    ON public.measurements (measurement_date, created_at);
