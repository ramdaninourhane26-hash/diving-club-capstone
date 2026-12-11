-- ============================================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Member B — Part 3: Triggers & Concurrency-Safe Booking Procedure
-- File: postgres/03b_logic_B.sql
-- Execute AFTER 03a_logic_A.sql (uses check_training_prerequisite)
-- ============================================================================

-- Concurrency-safe guarantee: max 1 active loan per physical equipment item
CREATE UNIQUE INDEX IF NOT EXISTS uq_equipment_active_loan
    ON equipment_loan (equipment_id)
    WHERE status = 'active';

-- ============================================================================
-- 1. TRIGGER : Validate Equipment Loan (condition, inspection, overlap)
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_validate_equipment_loan()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_condition       VARCHAR(15);
    v_next_inspection DATE;
    v_active_exists   BOOLEAN;
BEGIN
    IF NEW.status = 'active' THEN
        SELECT condition, next_inspection_date
        INTO v_condition, v_next_inspection
        FROM equipment
        WHERE equipment_id = NEW.equipment_id
        FOR UPDATE;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Equipment ID % does not exist.', NEW.equipment_id;
        END IF;

        IF v_condition <> 'good' THEN
            RAISE EXCEPTION 'Equipment ID % cannot be loaned (condition: %).',
                NEW.equipment_id, v_condition;
        END IF;

        IF v_next_inspection < CURRENT_DATE THEN
            RAISE EXCEPTION 'Equipment ID % inspection expired on %.',
                NEW.equipment_id, v_next_inspection;
        END IF;

        SELECT EXISTS (
            SELECT 1
            FROM equipment_loan
            WHERE equipment_id = NEW.equipment_id
              AND status = 'active'
              AND loan_id <> COALESCE(NEW.loan_id, -1)
        ) INTO v_active_exists;

        IF v_active_exists THEN
            RAISE EXCEPTION 'Equipment ID % already has an active loan.', NEW.equipment_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_equipment_loan ON equipment_loan;
CREATE TRIGGER trg_validate_equipment_loan
    BEFORE INSERT OR UPDATE ON equipment_loan
    FOR EACH ROW
    EXECUTE FUNCTION fn_validate_equipment_loan();

-- ============================================================================
-- 2. TRIGGER : Validate Buddy Assignment on dive_participant
-- ============================================================================
CREATE OR REPLACE FUNCTION fn_validate_participant_buddy()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_buddy_registered BOOLEAN;
BEGIN
    IF NEW.buddy_diver_id IS NOT NULL THEN
        SELECT EXISTS (
            SELECT 1
            FROM dive_participant
            WHERE trip_id = NEW.trip_id
              AND diver_id = NEW.buddy_diver_id
              AND booking_status IN ('confirmed', 'attended')
        ) INTO v_buddy_registered;

        IF NOT v_buddy_registered THEN
            RAISE EXCEPTION 'Buddy diver ID % is not registered on trip ID %.',
                NEW.buddy_diver_id, NEW.trip_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_participant_buddy ON dive_participant;
CREATE TRIGGER trg_validate_participant_buddy
    BEFORE INSERT OR UPDATE ON dive_participant
    FOR EACH ROW
    EXECUTE FUNCTION fn_validate_participant_buddy();

-- ============================================================================
-- 3. STORED PROCEDURE : Concurrency-Safe Trip Booking (SELECT ... FOR UPDATE)
-- ============================================================================
CREATE OR REPLACE PROCEDURE book_dive_trip(
    p_trip_id        INT,
    p_diver_id       INT,
    p_role           VARCHAR(20),
    p_amount         NUMERIC(10,2),
    p_payment_method VARCHAR(10),
    p_buddy_diver_id INT DEFAULT NULL,
    p_tags           TEXT[] DEFAULT '{}'
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_trip            RECORD;
    v_diver_status    VARCHAR(15);
    v_current_count   INT;
    v_level_max_depth INT;
    v_participant_id  INT;
BEGIN
    -- Step 1: Lock the dive_trip row to prevent concurrent overbooking
    SELECT trip_id, trip_date, trip_type, target_level_id, planned_max_depth, capacity, status
    INTO v_trip
    FROM dive_trip
    WHERE trip_id = p_trip_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Trip ID % does not exist.', p_trip_id;
    END IF;

    IF v_trip.status <> 'open' THEN
        RAISE EXCEPTION 'Trip ID % is not open for booking (status: %).', p_trip_id, v_trip.status;
    END IF;

    -- Step 2: Check diver status
    SELECT status INTO v_diver_status
    FROM diver
    WHERE diver_id = p_diver_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Diver ID % does not exist.', p_diver_id;
    END IF;

    IF v_diver_status <> 'active' THEN
        RAISE EXCEPTION 'Diver ID % is not active (status: %).', p_diver_id, v_diver_status;
    END IF;

    -- Step 3: Check remaining capacity under row lock
    SELECT COUNT(*)
    INTO v_current_count
    FROM dive_participant
    WHERE trip_id = p_trip_id
      AND booking_status IN ('confirmed', 'attended');

    IF v_current_count >= v_trip.capacity THEN
        RAISE EXCEPTION 'Trip ID % is full (% / % spots taken).',
            p_trip_id, v_current_count, v_trip.capacity;
    END IF;

    -- Step 4: Eligibility check for training trips (reuses Member A's function)
    IF v_trip.trip_type = 'training' THEN
        SELECT configured_max_depth
        INTO v_level_max_depth
        FROM certification_level
        WHERE level_id = v_trip.target_level_id;

        IF v_trip.planned_max_depth > v_level_max_depth THEN
            RAISE EXCEPTION 'Planned depth (%m) exceeds level limit (%m).',
                v_trip.planned_max_depth, v_level_max_depth;
        END IF;

        IF NOT check_training_prerequisite(p_diver_id, v_trip.target_level_id) THEN
            RAISE EXCEPTION 'Diver ID % lacks the required valid prerequisite for level_id = %.',
                p_diver_id, v_trip.target_level_id;
        END IF;
    END IF;

    -- Step 5: Register participant
    INSERT INTO dive_participant (trip_id, diver_id, booking_status, role, buddy_diver_id, tags)
    VALUES (p_trip_id, p_diver_id, 'confirmed', p_role, p_buddy_diver_id, p_tags)
    RETURNING participant_id INTO v_participant_id;

    -- Step 6: Create initial pending payment (1:1 with participant)
    INSERT INTO payment (participant_id, amount, payment_method, payment_status)
    VALUES (v_participant_id, p_amount, p_payment_method, 'pending');

    RAISE NOTICE 'Booking confirmed: participant_id = %, trip_id = %, spots remaining = %.',
        v_participant_id, p_trip_id, (v_trip.capacity - v_current_count - 1);
END;
$$;

-- ============================================================================
-- 4. TRIGGER : Enforce dive_trip depth limits at database level
--    - All trips: planned_max_depth <= dive_site.site_max_depth
--    - Training trips: planned_max_depth <= certification_level.configured_max_depth
-- ============================================================================

CREATE OR REPLACE FUNCTION fn_validate_dive_trip_training_depth()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_site_name       VARCHAR(100);
    v_site_max_depth  INTEGER;
    v_level_code      VARCHAR(2);
    v_level_max_depth INTEGER;
BEGIN
    SELECT name, site_max_depth
    INTO v_site_name, v_site_max_depth
    FROM dive_site
    WHERE site_id = NEW.site_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Dive trip references unknown site ID %.', NEW.site_id;
    END IF;

    IF NEW.planned_max_depth > v_site_max_depth THEN
        RAISE EXCEPTION
            'Dive trip planned depth (%m) exceeds site "%" max depth (%m).',
            NEW.planned_max_depth, v_site_name, v_site_max_depth;
    END IF;

    -- Exploration rule (<= 12m) is enforced by chk_trip_type_rules;
    -- training trips must also respect certification_level.configured_max_depth.
    IF NEW.trip_type <> 'training' THEN
        RETURN NEW;
    END IF;

    IF NEW.target_level_id IS NULL THEN
        RAISE EXCEPTION 'Training trip % must define a target certification level.', COALESCE(NEW.trip_id, -1);
    END IF;

    SELECT code, configured_max_depth
    INTO v_level_code, v_level_max_depth
    FROM certification_level
    WHERE level_id = NEW.target_level_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Training trip references unknown certification level ID %.', NEW.target_level_id;
    END IF;

    IF NEW.planned_max_depth > v_level_max_depth THEN
        RAISE EXCEPTION
            'Training trip planned depth (%m) exceeds % configured max depth (%m).',
            NEW.planned_max_depth, v_level_code, v_level_max_depth;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_dive_trip_training_depth ON dive_trip;
CREATE TRIGGER trg_validate_dive_trip_training_depth
BEFORE INSERT OR UPDATE
ON dive_trip
FOR EACH ROW
EXECUTE FUNCTION fn_validate_dive_trip_training_depth();


-- ============================================================================
-- 5. TRIGGER : Prevent lowering a certification max depth below existing
--    training trips that already reference that level.
-- ============================================================================

CREATE OR REPLACE FUNCTION fn_validate_certification_level_max_depth_update()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_conflicting_trip_id INTEGER;
    v_conflicting_depth   INTEGER;
BEGIN
    IF NEW.configured_max_depth >= OLD.configured_max_depth THEN
        RETURN NEW;
    END IF;

    SELECT trip_id, planned_max_depth
    INTO v_conflicting_trip_id, v_conflicting_depth
    FROM dive_trip
    WHERE trip_type = 'training'
      AND target_level_id = NEW.level_id
      AND planned_max_depth > NEW.configured_max_depth
    ORDER BY planned_max_depth DESC, trip_id
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION
            'Cannot reduce % max depth to %m: training trip % is planned at %m.',
            NEW.code, NEW.configured_max_depth, v_conflicting_trip_id, v_conflicting_depth;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_certification_level_max_depth_update ON certification_level;
CREATE TRIGGER trg_validate_certification_level_max_depth_update
BEFORE UPDATE OF configured_max_depth
ON certification_level
FOR EACH ROW
EXECUTE FUNCTION fn_validate_certification_level_max_depth_update();

-- ============================================================================
-- 6. TRIGGER : Prevent lowering a dive_site max depth below existing trips
--    that already reference that site.
-- ============================================================================

CREATE OR REPLACE FUNCTION fn_validate_dive_site_max_depth_update()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
DECLARE
    v_conflicting_trip_id INTEGER;
    v_conflicting_depth   INTEGER;
BEGIN
    IF NEW.site_max_depth >= OLD.site_max_depth THEN
        RETURN NEW;
    END IF;

    SELECT trip_id, planned_max_depth
    INTO v_conflicting_trip_id, v_conflicting_depth
    FROM dive_trip
    WHERE site_id = NEW.site_id
      AND planned_max_depth > NEW.site_max_depth
    ORDER BY planned_max_depth DESC, trip_id
    LIMIT 1;

    IF FOUND THEN
        RAISE EXCEPTION
            'Cannot reduce site "%" max depth to %m: trip % is planned at %m.',
            NEW.name, NEW.site_max_depth, v_conflicting_trip_id, v_conflicting_depth;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_validate_dive_site_max_depth_update ON dive_site;
CREATE TRIGGER trg_validate_dive_site_max_depth_update
BEFORE UPDATE OF site_max_depth
ON dive_site
FOR EACH ROW
EXECUTE FUNCTION fn_validate_dive_site_max_depth_update();
