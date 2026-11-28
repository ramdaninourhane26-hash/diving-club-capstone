
-- =========================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Member A - Part 4: Views and Roles
-- File: 04a_views_roles_A.sql
-- =========================================================


-- =========================================================
-- 1. VIEW: TRIP PARTICIPANTS
-- Displays participants with their trip, site and instructor.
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
-- Counts trips, valid participants and paid revenue.
-- Cancelled bookings and no-shows are excluded.
-- =========================================================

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
-- 3. CREATE DATABASE ROLES
-- NOLOGIN roles are group roles, not individual accounts.
-- =========================================================

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'club_admin'
    ) THEN
        CREATE ROLE club_admin NOLOGIN;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'club_instructor'
    ) THEN
        CREATE ROLE club_instructor NOLOGIN;
    END IF;

    IF NOT EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'club_staff'
    ) THEN
        CREATE ROLE club_staff NOLOGIN;
    END IF;
END;
$$;


-- =========================================================
-- 4. SCHEMA ACCESS
-- All roles need access to the public schema.
-- =========================================================

GRANT USAGE ON SCHEMA public
TO club_admin, club_instructor, club_staff;


-- =========================================================
-- 5. ADMIN PRIVILEGES
-- =========================================================

GRANT ALL PRIVILEGES
ON ALL TABLES IN SCHEMA public
TO club_admin;

GRANT ALL PRIVILEGES
ON ALL SEQUENCES IN SCHEMA public
TO club_admin;

GRANT EXECUTE
ON ALL FUNCTIONS IN SCHEMA public
TO club_admin;


-- =========================================================
-- 6. INSTRUCTOR PRIVILEGES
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
   dive_participant
TO club_instructor;

GRANT SELECT
ON v_trip_participants,
   mv_monthly_trip_stats
TO club_instructor;

-- Instructors can record and update training test results.
GRANT INSERT, UPDATE
ON training_test
TO club_instructor;

-- Required for generated training test IDs.
GRANT USAGE
ON ALL SEQUENCES IN SCHEMA public
TO club_instructor;


-- =========================================================
-- 7. STAFF PRIVILEGES
-- =========================================================

GRANT SELECT
ON diver,
   instructor,
   dive_site,
   dive_trip,
   dive_participant,
   equipment
TO club_staff;

GRANT SELECT
ON v_trip_participants,
   mv_monthly_trip_stats
TO club_staff;

-- Staff can manage payments and equipment loans.
GRANT SELECT, INSERT, UPDATE
ON payment, equipment_loan
TO club_staff;

-- Required for generated payment and loan IDs.
GRANT USAGE
ON ALL SEQUENCES IN SCHEMA public
TO club_staff;


-- =========================================================
-- END OF MEMBER A VIEWS AND ROLES
-- =========================================================
