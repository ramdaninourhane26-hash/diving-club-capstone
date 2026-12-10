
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


-- 4. TRIGGER FUNCTION / TRIGGER:
-- Enforce exact certification prerequisite mapping at DB level.
-- P1 -> no prerequisite, P2 -> P1, P3 -> P2, and no self-reference.

CREATE OR REPLACE FUNCTION fn_validate_certification_level_prerequisite()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_prereq_code VARCHAR(2);
BEGIN
    IF NEW.code NOT IN ('P1', 'P2', 'P3') THEN
        RAISE EXCEPTION 'Unsupported certification code: %', NEW.code;
    END IF;

    IF NEW.prerequisite_level_id IS NOT NULL AND NEW.prerequisite_level_id = NEW.level_id THEN
        RAISE EXCEPTION 'Certification level % cannot reference itself as prerequisite.', NEW.code;
    END IF;

    IF NEW.code = 'P1' THEN
        IF NEW.prerequisite_level_id IS NOT NULL THEN
            RAISE EXCEPTION 'P1 must not have a prerequisite level.';
        END IF;
        RETURN NEW;
    END IF;

    -- P2 / P3 must reference an existing level with the expected code.
    SELECT code
    INTO v_prereq_code
    FROM certification_level
    WHERE level_id = NEW.prerequisite_level_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Certification level % requires an existing prerequisite level.', NEW.code;
    END IF;

    IF NEW.code = 'P2' AND v_prereq_code <> 'P1' THEN
        RAISE EXCEPTION 'P2 prerequisite must be P1 (found: %).', v_prereq_code;
    END IF;

    IF NEW.code = 'P3' AND v_prereq_code <> 'P2' THEN
        RAISE EXCEPTION 'P3 prerequisite must be P2 (found: %).', v_prereq_code;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_certification_level_prerequisite ON certification_level;
CREATE TRIGGER trg_validate_certification_level_prerequisite
BEFORE INSERT OR UPDATE
ON certification_level
FOR EACH ROW
EXECUTE FUNCTION fn_validate_certification_level_prerequisite();


-- 5. TRIGGER FUNCTION / TRIGGER:
-- Prevent awarding P2/P3 without a valid prerequisite certification held by
-- the same diver. Also prevent invalidating a prerequisite while a dependent
-- higher-level certification remains valid for the same diver.

CREATE OR REPLACE FUNCTION fn_validate_diver_certification_prerequisite()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_level_code         VARCHAR(2);
    v_prereq_level_id    INTEGER;
    v_prereq_code        VARCHAR(2);
    v_has_prereq         BOOLEAN;
    v_new_is_valid       BOOLEAN;
    v_old_is_valid       BOOLEAN;
    v_depends_exists     BOOLEAN;
BEGIN
    SELECT code, prerequisite_level_id
    INTO v_level_code, v_prereq_level_id
    FROM certification_level
    WHERE level_id = NEW.level_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Certification level % does not exist.', NEW.level_id;
    END IF;

    v_new_is_valid := (
        NEW.status = 'valid'
        AND (NEW.expiration_date IS NULL OR NEW.expiration_date >= CURRENT_DATE)
    );

    -- INSERT / UPDATE: awarding or keeping a higher-level cert requires the
    -- matching valid prerequisite cert for the same diver.
    IF v_new_is_valid AND v_level_code IN ('P2', 'P3') THEN
        IF v_prereq_level_id IS NULL THEN
            RAISE EXCEPTION 'Certification level % is missing its prerequisite mapping.', v_level_code;
        END IF;

        SELECT code INTO v_prereq_code
        FROM certification_level
        WHERE level_id = v_prereq_level_id;

        SELECT EXISTS (
            SELECT 1
            FROM diver_certification dc
            WHERE dc.diver_id = NEW.diver_id
              AND dc.level_id = v_prereq_level_id
              AND dc.status = 'valid'
              AND (dc.expiration_date IS NULL OR dc.expiration_date >= CURRENT_DATE)
              AND dc.diver_cert_id <> COALESCE(NEW.diver_cert_id, -1)
        ) INTO v_has_prereq;

        IF NOT v_has_prereq THEN
            RAISE EXCEPTION
                'Certification rejected: diver % must hold a valid % certification before %.',
                NEW.diver_id, v_prereq_code, v_level_code;
        END IF;
    END IF;

    -- UPDATE: do not invalidate a prerequisite while a dependent higher-level
    -- certification remains valid for the same diver.
    IF TG_OP = 'UPDATE' THEN
        v_old_is_valid := (
            OLD.status = 'valid'
            AND (OLD.expiration_date IS NULL OR OLD.expiration_date >= CURRENT_DATE)
        );

        IF v_old_is_valid AND NOT v_new_is_valid THEN
            SELECT EXISTS (
                SELECT 1
                FROM diver_certification dc
                JOIN certification_level dep ON dep.level_id = dc.level_id
                WHERE dc.diver_id = OLD.diver_id
                  AND dep.prerequisite_level_id = OLD.level_id
                  AND dc.status = 'valid'
                  AND (dc.expiration_date IS NULL OR dc.expiration_date >= CURRENT_DATE)
                  AND dc.diver_cert_id <> OLD.diver_cert_id
            ) INTO v_depends_exists;

            IF v_depends_exists THEN
                RAISE EXCEPTION
                    'Cannot invalidate % certification for diver % because a dependent higher-level certification is still valid.',
                    v_level_code, OLD.diver_id;
            END IF;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_diver_certification_prerequisite ON diver_certification;
CREATE TRIGGER trg_validate_diver_certification_prerequisite
BEFORE INSERT OR UPDATE
ON diver_certification
FOR EACH ROW
EXECUTE FUNCTION fn_validate_diver_certification_prerequisite();


-- =========================================================
-- END OF MEMBER A LOGIC
-- =========================================================
