-- ============================================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Member B — Part 4: Row-Level Security (RLS) & Concurrency Test Scenario
-- File: postgres/04b_rls_concurrency_B.sql
-- Execute AFTER 04a_views_roles_A.sql (roles club_admin, club_instructor, club_staff, club_diver)
-- ============================================================================

-- ============================================================================
-- 1. ROW-LEVEL SECURITY (RLS) ON dive_participant
-- ============================================================================
ALTER TABLE dive_participant ENABLE ROW LEVEL SECURITY;
ALTER TABLE dive_participant FORCE ROW LEVEL SECURITY;

-- Clean up any existing policies (including legacy names from earlier drafts)
DROP POLICY IF EXISTS participant_admin_all            ON dive_participant;
DROP POLICY IF EXISTS participant_instructor_read      ON dive_participant;
DROP POLICY IF EXISTS participant_staff_read           ON dive_participant;
DROP POLICY IF EXISTS participant_diver_read_own       ON dive_participant;
DROP POLICY IF EXISTS pol_admin_all_participants       ON dive_participant;
DROP POLICY IF EXISTS pol_staff_all_participants       ON dive_participant;
DROP POLICY IF EXISTS pol_instructor_own_trips_select  ON dive_participant;
DROP POLICY IF EXISTS pol_instructor_own_trips_update  ON dive_participant;
DROP POLICY IF EXISTS pol_diver_own_participants       ON dive_participant;

-- Admin: full access to all participants
CREATE POLICY pol_admin_all_participants
    ON dive_participant
    FOR ALL
    TO club_admin
    USING (true)
    WITH CHECK (true);

-- Staff: full access to manage bookings and attendance
CREATE POLICY pol_staff_all_participants
    ON dive_participant
    FOR ALL
    TO club_staff
    USING (true)
    WITH CHECK (true);

-- Instructor: SELECT only participants on trips assigned to this instructor
CREATE POLICY pol_instructor_own_trips_select
    ON dive_participant
    FOR SELECT
    TO club_instructor
    USING (
        EXISTS (
            SELECT 1
            FROM dive_trip dt
            WHERE dt.trip_id = dive_participant.trip_id
              AND dt.instructor_id = NULLIF(current_setting('app.current_instructor_id', true), '')::INT
        )
    );

-- Instructor: UPDATE (e.g. attendance / tags) only on their own trips
CREATE POLICY pol_instructor_own_trips_update
    ON dive_participant
    FOR UPDATE
    TO club_instructor
    USING (
        EXISTS (
            SELECT 1
            FROM dive_trip dt
            WHERE dt.trip_id = dive_participant.trip_id
              AND dt.instructor_id = NULLIF(current_setting('app.current_instructor_id', true), '')::INT
        )
    )
    WITH CHECK (
        EXISTS (
            SELECT 1
            FROM dive_trip dt
            WHERE dt.trip_id = dive_participant.trip_id
              AND dt.instructor_id = NULLIF(current_setting('app.current_instructor_id', true), '')::INT
        )
    );

-- Diver: SELECT only their own participation records
CREATE POLICY pol_diver_own_participants
    ON dive_participant
    FOR SELECT
    TO club_diver
    USING (
        diver_id = NULLIF(current_setting('app.current_diver_id', true), '')::INT
    );

-- ============================================================================
-- 2. RLS VERIFICATION TEST (non-destructive check inside a transaction)
-- ============================================================================
-- Instructor 1 is assigned to trips 1, 3, and 10 (6 participants total in seed),
-- and must NOT see participants from trips 2, 5, 6, 7.
BEGIN;
SET LOCAL ROLE club_instructor;
SET LOCAL app.current_instructor_id = '1';

DO $$
DECLARE
    v_visible_count INT;
    v_other_count   INT;
BEGIN
    SELECT COUNT(*) INTO v_visible_count FROM dive_participant;
    SELECT COUNT(*) INTO v_other_count FROM dive_participant WHERE trip_id NOT IN (1, 3, 10);

    IF v_visible_count = 0 OR v_other_count <> 0 THEN
        RAISE EXCEPTION 'RLS check failed for club_instructor=1: visible=%, other=%',
            v_visible_count, v_other_count;
    END IF;

    RAISE NOTICE 'RLS check passed for club_instructor=1: % rows visible (all on trips 1, 3, 10).',
        v_visible_count;
END;
$$;
ROLLBACK;

-- ============================================================================
-- 3. CONCURRENCY TEST SCENARIO (2 simultaneous psql sessions)
-- Target: trip_id = 10 (capacity = 2, currently 1 confirmed -> 1 spot left)
-- ============================================================================
/*
-- Open TWO PowerShell terminals and connect both to diving_club:
--   docker exec -it advdb-postgres psql -U student -d diving_club

-- [TERMINAL 1]
BEGIN;
CALL book_dive_trip(10, 4, 'tourist', 4500.00, 'cash');
-- Notice: booking succeeds, 0 spots remaining. DO NOT COMMIT YET!

-- [TERMINAL 2] (while Terminal 1 is still open)
BEGIN;
CALL book_dive_trip(10, 6, 'tourist', 4500.00, 'card');
-- Notice: Terminal 2 BLOCKS and waits on the FOR UPDATE row lock on dive_trip(10).

-- [TERMINAL 1]
COMMIT;

-- [TERMINAL 2] (immediately unblocks)
-- Expected result: ERROR: Trip ID 10 is full (2 / 2 spots taken).
ROLLBACK;

-- Final verification (must return exactly 2 confirmed participants, never 3):
SELECT trip_id, COUNT(*) AS confirmed_count
FROM dive_participant
WHERE trip_id = 10 AND booking_status IN ('confirmed', 'attended')
GROUP BY trip_id;
*/
