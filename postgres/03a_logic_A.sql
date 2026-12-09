
-- =========================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Member A - Part 3: Functions and Triggers
-- File: 03a_logic_A.sql
-- =========================================================


-- 1. FUNCTION: Check training prerequisite
-- P1 is required for P2
-- P2 is required for P3

CREATE OR REPLACE FUNCTION check_training_prerequisite(
    p_diver_id INTEGER,
    p_target_level_id INTEGER
)
RETURNS BOOLEAN
LANGUAGE plpgsql
AS $$
DECLARE
    v_prerequisite_level_id INTEGER;
    v_has_certificate BOOLEAN;
BEGIN
    SELECT prerequisite_level_id
    INTO v_prerequisite_level_id
    FROM certification_level
    WHERE level_id = p_target_level_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Certification level % does not exist',
            p_target_level_id;
    END IF;

    -- P1 has no prerequisite
    IF v_prerequisite_level_id IS NULL THEN
        RETURN TRUE;
    END IF;

    -- Check whether diver owns a valid prerequisite certificate
    SELECT EXISTS (
        SELECT 1
        FROM diver_certification
        WHERE diver_id = p_diver_id
          AND level_id = v_prerequisite_level_id
          AND status = 'valid'
          AND (
              expiration_date IS NULL
              OR expiration_date >= CURRENT_DATE
          )
    )
    INTO v_has_certificate;

    RETURN v_has_certificate;
END;
$$;


-- 2. TRIGGER FUNCTION:
-- Prevent enrollment without the required certificate

CREATE OR REPLACE FUNCTION trg_check_training_prerequisite()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT check_training_prerequisite(
        NEW.diver_id,
        NEW.target_level_id
    ) THEN
        RAISE EXCEPTION
            'Enrollment rejected: diver % does not have the required prerequisite certificate',
            NEW.diver_id;
    END IF;

    RETURN NEW;
END;
$$;


-- Create the trigger

DROP TRIGGER IF EXISTS before_training_enrollment_check ON training_enrollment;
CREATE TRIGGER before_training_enrollment_check
BEFORE INSERT OR UPDATE
ON training_enrollment
FOR EACH ROW
EXECUTE FUNCTION trg_check_training_prerequisite();


-- 3. FUNCTION: Get trip statistics
-- Counts the participants registered for a dive trip.
-- Expected Member B column: dive_participant.trip_id

CREATE OR REPLACE FUNCTION get_trip_stats(
    p_trip_id INTEGER
)
RETURNS TABLE (
    trip_id INTEGER,
    participant_count BIGINT
)
LANGUAGE sql
AS $$
    SELECT
        dp.trip_id,
        COUNT(DISTINCT dp.diver_id) AS participant_count
    FROM dive_participant dp
    WHERE dp.trip_id = p_trip_id
    GROUP BY dp.trip_id;
$$;


-- =========================================================
-- END OF MEMBER A LOGIC
-- =========================================================
