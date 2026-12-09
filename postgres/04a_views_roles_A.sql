-- =========================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Member A - Part 4: Views, Roles, and Privileges
-- File: 04a_views_roles_A.sql
-- =========================================================


-- =========================================================
-- 1. VIEW: TRIP PARTICIPANTS
-- Uses security_invoker = true so caller RLS policies apply.
-- =========================================================

CREATE OR REPLACE VIEW v_trip_participants
WITH (security_invoker = true)
AS
SELECT
    dp.participant_id,
    dp.trip_id,
    dp.diver_id,
    d.full_name AS diver_name,
    dp.booking_status,
    dp.role AS participant_role,
    dp.buddy_diver_id,
    t.trip_date,
    t.trip_type,
    t.status AS trip_status,
    ds.site_id,
    ds.name AS site_name,
    i.instructor_id,
    i.full_name AS instructor_name
FROM dive_participant dp
JOIN diver d
    ON dp.diver_id = d.diver_id
JOIN dive_trip t
    ON dp.trip_id = t.trip_id
JOIN dive_site ds
    ON t.site_id = ds.site_id
JOIN instructor i
    ON t.instructor_id = i.instructor_id;


-- =========================================================
-- 2. MATERIALIZED VIEW: MONTHLY TRIP STATISTICS
-- =========================================================

DROP MATERIALIZED VIEW IF EXISTS mv_monthly_trip_stats;

CREATE MATERIALIZED VIEW mv_monthly_trip_stats AS
SELECT
    DATE_TRUNC('month', t.trip_date)::DATE AS trip_month,
    COUNT(DISTINCT t.trip_id) AS total_trips,
    COUNT(DISTINCT dp.participant_id) FILTER (
        WHERE dp.booking_status IN ('confirmed', 'attended')
    ) AS total_participants,
    COALESCE(
        SUM(p.amount) FILTER (
            WHERE p.payment_status = 'paid'
        ),
        0
    ) AS total_revenue
FROM dive_trip t
LEFT JOIN dive_participant dp
    ON t.trip_id = dp.trip_id
LEFT JOIN payment p
    ON dp.participant_id = p.participant_id
GROUP BY DATE_TRUNC('month', t.trip_date)::DATE;


-- =========================================================
-- 3. CREATE GROUP ROLES
-- NOLOGIN: roles are assigned to database users or via SET ROLE.
-- =========================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'club_admin') THEN
        CREATE ROLE club_admin NOLOGIN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'club_instructor') THEN
        CREATE ROLE club_instructor NOLOGIN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'club_staff') THEN
        CREATE ROLE club_staff NOLOGIN;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'club_diver') THEN
        CREATE ROLE club_diver NOLOGIN;
    END IF;
END;
$$;


-- =========================================================
-- 4. CLEAN UP LEGACY HELPER OBJECTS (if re-running old drafts)
-- Keeps the core schema strictly at the 12 domain tables.
-- =========================================================

DROP FUNCTION IF EXISTS public.current_diver_id() CASCADE;
DROP TABLE IF EXISTS public.diver_db_account CASCADE;


-- =========================================================
-- 5. SCHEMA & DEFAULT REVOKE
-- =========================================================

REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA public FROM PUBLIC;

GRANT USAGE ON SCHEMA public
TO club_admin,
   club_instructor,
   club_staff,
   club_diver;


-- =========================================================
-- 6. ADMIN PRIVILEGES
-- =========================================================

GRANT ALL PRIVILEGES
ON ALL TABLES IN SCHEMA public
TO club_admin;

GRANT ALL PRIVILEGES
ON ALL SEQUENCES IN SCHEMA public
TO club_admin;


-- =========================================================
-- 7. INSTRUCTOR PRIVILEGES
-- Instructors can read club data, record training test scores,
-- and update participant attendance/tags on their own trips (enforced by RLS).
-- =========================================================

GRANT SELECT
ON diver,
   instructor,
   certification_level,
   diver_certification,
   training_enrollment,
   training_test,
   dive_site,
   dive_trip,
   equipment
TO club_instructor;

GRANT SELECT, UPDATE
ON dive_participant
TO club_instructor;

GRANT SELECT
ON v_trip_participants,
   mv_monthly_trip_stats
TO club_instructor;

GRANT INSERT, UPDATE
ON training_test
TO club_instructor;

GRANT USAGE
ON ALL SEQUENCES IN SCHEMA public
TO club_instructor;


-- =========================================================
-- 8. STAFF PRIVILEGES
-- Staff manage bookings, equipment loans, and payments.
-- SELECT, UPDATE on dive_trip allows book_dive_trip's SELECT ... FOR UPDATE.
-- =========================================================

GRANT SELECT
ON diver,
   instructor,
   certification_level,
   diver_certification,
   dive_site,
   equipment
TO club_staff;

GRANT SELECT, UPDATE
ON dive_trip
TO club_staff;

GRANT SELECT, INSERT, UPDATE
ON dive_participant,
   payment,
   equipment_loan
TO club_staff;

GRANT SELECT
ON v_trip_participants,
   mv_monthly_trip_stats
TO club_staff;

GRANT USAGE
ON ALL SEQUENCES IN SCHEMA public
TO club_staff;


-- =========================================================
-- 9. DIVER PRIVILEGES
-- Divers can view their own participation rows (restricted by RLS).
-- =========================================================

GRANT SELECT
ON dive_site,
   dive_trip,
   dive_participant
TO club_diver;


-- =========================================================
-- 10. ROUTINE EXECUTE PRIVILEGES
-- =========================================================

REVOKE EXECUTE
ON ALL ROUTINES IN SCHEMA public
FROM PUBLIC,
     club_instructor,
     club_staff,
     club_diver;

GRANT EXECUTE
ON ALL ROUTINES IN SCHEMA public
TO club_admin;

GRANT EXECUTE
ON FUNCTION check_training_prerequisite(INTEGER, INTEGER),
            get_trip_stats(INTEGER)
TO club_instructor, club_staff;

GRANT EXECUTE
ON PROCEDURE book_dive_trip(INT, INT, VARCHAR, NUMERIC, VARCHAR, INT, TEXT[])
TO club_staff;


-- =========================================================
-- END OF MEMBER A - PART 4
-- =========================================================
