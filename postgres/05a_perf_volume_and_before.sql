-- ============================================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Component C — Step C1 & C2: Bulk Volume Generation & BEFORE-Index Baseline
-- File: postgres/05a_perf_volume_and_before.sql
-- Execute AFTER 04b_rls_concurrency_B.sql on a fresh seeded database
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. DROP ANY PERFORMANCE INDEXES (ensure true un-indexed baseline)
-- ----------------------------------------------------------------------------
DROP INDEX IF EXISTS idx_participant_tags_gin;
DROP INDEX IF EXISTS idx_dive_site_features_gin;
DROP INDEX IF EXISTS idx_dive_trip_status_date;
DROP INDEX IF EXISTS idx_participant_trip_status;
DROP INDEX IF EXISTS idx_payment_status_date;

-- ----------------------------------------------------------------------------
-- 2. SCALE UP ENTITIES & MAIN EVENT TABLES (preserving existing seed rows)
--    - diver:            +9,980     -> 10,000 total rows
--    - dive_trip:        +19,990    -> 20,000 total rows
--    - dive_participant: +1,100,000 -> 1,100,015 total rows
--    - payment:          +1,100,000 -> 1,100,015 total rows
-- ----------------------------------------------------------------------------

-- 2a. Divers (IDs 21..10000)
INSERT INTO diver (
    diver_id, full_name, email, phone,
    birth_date, client_type, membership_date, status
)
SELECT
    20 + g,
    'Perf Diver ' || (20 + g),
    'perf_diver_' || (20 + g) || '@example.test',
    '066' || LPAD(g::TEXT, 7, '0'),
    DATE '1975-01-01' + (g % 10000),
    CASE WHEN g % 3 = 0 THEN 'member' ELSE 'tourist' END,
    CASE WHEN g % 3 = 0 THEN DATE '2024-01-01' + (g % 700) ELSE NULL END,
    CASE WHEN g % 25 = 0 THEN 'inactive' ELSE 'active' END
FROM generate_series(1, 9980) AS g;

-- 2b. Dive trips (IDs 11..20000, respecting chk_trip_type_rules and site_max_depth)
INSERT INTO dive_trip (
    trip_id, site_id, instructor_id, trip_date,
    trip_type, target_level_id, planned_max_depth, capacity, status
)
SELECT
    10 + g,
    CASE
        WHEN g % 3 <> 0 THEN 1 + (g % 6)
        WHEN (1 + (g % 3)) = 1 THEN 1 + (g % 5)                 -- sites 1..5 (site_max_depth >= 18)
        WHEN (1 + (g % 3)) = 2 THEN (ARRAY[2, 3, 4, 5])[1 + (g % 4)] -- sites >= 25m
        ELSE (ARRAY[3, 4])[1 + (g % 2)]                          -- sites >= 35m
    END,
    1 + (g % 5),
    TIMESTAMP '2025-01-01 08:00:00'
        + ((g % 730) * INTERVAL '1 day')
        + ((g % 4) * INTERVAL '2 hours'),
    CASE WHEN g % 3 = 0 THEN 'training' ELSE 'exploration' END,
    CASE WHEN g % 3 = 0 THEN 1 + (g % 3) ELSE NULL END,
    CASE
        WHEN g % 3 <> 0 THEN 6 + (g % 7)
        WHEN (1 + (g % 3)) = 1 THEN 18
        WHEN (1 + (g % 3)) = 2 THEN 25
        ELSE 35
    END,
    60 + (g % 20),
    CASE
        WHEN g % 10 = 0 THEN 'open'
        WHEN g % 10 = 1 THEN 'planned'
        WHEN g % 20 = 2 THEN 'cancelled'
        ELSE 'completed'
    END
FROM generate_series(1, 19990) AS g;

-- 2c. Dive participants (+1,100,000 rows)
-- Temporarily disable row-by-row buddy validation trigger for bulk load
-- (bulk rows have buddy_diver_id = NULL); re-enable immediately after.
ALTER TABLE dive_participant DISABLE TRIGGER trg_validate_participant_buddy;

INSERT INTO dive_participant (
    trip_id, diver_id, booking_status, booked_at, role, buddy_diver_id, tags
)
SELECT
    11 + ((g - 1) % 19990) AS trip_id,
    21 + ((((g - 1) % 19990) + ((g - 1) / 19990)) % 9980) AS diver_id,
    CASE
        WHEN g % 20 = 0 THEN 'no_show'
        WHEN g % 10 = 0 THEN 'cancelled'
        WHEN g % 5  = 0 THEN 'attended'
        ELSE 'confirmed'
    END AS booking_status,
    TIMESTAMP '2025-01-01 09:00:00' + ((g % 700) * INTERVAL '1 day'),
    CASE
        WHEN g % 3 = 0 THEN 'student'
        WHEN g % 3 = 1 THEN 'certified_diver'
        ELSE 'tourist'
    END AS role,
    NULL::INT AS buddy_diver_id,
    CASE
        WHEN g % 500 = 0 THEN ARRAY['full_rental', 'bapteme']
        WHEN g % 5   = 0 THEN ARRAY['full_rental', 'p1_course']
        WHEN g % 5   = 1 THEN ARRAY['own_gear', 'photo']
        WHEN g % 5   = 2 THEN ARRAY['deep_prep', 'nitrox']
        WHEN g % 5   = 3 THEN ARRAY['night_dive', 'own_gear']
        ELSE                  ARRAY['bapteme', 'photo']
    END AS tags
FROM generate_series(1, 1100000) AS g;

ALTER TABLE dive_participant ENABLE TRIGGER trg_validate_participant_buddy;

-- 2d. Payments (+1,100,000 rows, 1:1 with the newly inserted participants)
INSERT INTO payment (
    participant_id, amount, payment_date, payment_method, payment_status
)
SELECT
    dp.participant_id,
    (3500 + ((dp.participant_id % 10) * 500))::NUMERIC(10,2),
    dp.booked_at + INTERVAL '15 minutes',
    CASE
        WHEN dp.participant_id % 3 = 0 THEN 'card'
        WHEN dp.participant_id % 3 = 1 THEN 'cash'
        ELSE 'transfer'
    END,
    CASE
        WHEN dp.participant_id % 50 = 0 THEN 'pending'
        WHEN dp.participant_id % 20 = 1 THEN 'refunded'
        ELSE 'paid'
    END
FROM dive_participant dp
LEFT JOIN payment p ON p.participant_id = dp.participant_id
WHERE p.payment_id IS NULL;

-- Sync identity sequences after bulk generation
SELECT setval(pg_get_serial_sequence('dive_trip',        'trip_id'),        (SELECT MAX(trip_id)        FROM dive_trip));
SELECT setval(pg_get_serial_sequence('dive_participant', 'participant_id'), (SELECT MAX(participant_id) FROM dive_participant));
SELECT setval(pg_get_serial_sequence('payment',          'payment_id'),     (SELECT MAX(payment_id)     FROM payment));

-- Update planner statistics and Visibility Map (outside transaction block)
VACUUM ANALYZE diver;
VACUUM ANALYZE dive_site;
VACUUM ANALYZE dive_trip;
VACUUM ANALYZE dive_participant;
VACUUM ANALYZE payment;
CHECKPOINT;

-- Report table row counts
SELECT 'diver'            AS table_name, COUNT(*) AS row_count FROM diver
UNION ALL
SELECT 'dive_trip',                      COUNT(*) FROM dive_trip
UNION ALL
SELECT 'dive_participant',               COUNT(*) FROM dive_participant
UNION ALL
SELECT 'payment',                        COUNT(*) FROM payment;

-- ----------------------------------------------------------------------------
-- 3. BEFORE-INDEX BASELINE: EXPLAIN (ANALYZE, BUFFERS) FOR 3 QUERIES
-- ----------------------------------------------------------------------------

-- Query 1 (GIN target): Array containment search on dive_participant.tags
EXPLAIN (ANALYZE, BUFFERS)
SELECT participant_id, trip_id, diver_id, tags
FROM dive_participant
WHERE tags @> ARRAY['full_rental', 'bapteme'];

-- Query 2 (Composite B-tree target): Open trips in date range + confirmed count
EXPLAIN (ANALYZE, BUFFERS)
SELECT dt.trip_id, dt.trip_date, dt.trip_type, dt.capacity,
       COUNT(dp.booking_status) FILTER (WHERE dp.booking_status IN ('confirmed', 'attended')) AS booked
FROM dive_trip dt
LEFT JOIN dive_participant dp ON dp.trip_id = dt.trip_id
WHERE dt.status = 'open'
  AND dt.trip_date >= TIMESTAMP '2026-06-01 00:00:00'
  AND dt.trip_date <  TIMESTAMP '2026-09-01 00:00:00'
GROUP BY dt.trip_id, dt.trip_date, dt.trip_type, dt.capacity
ORDER BY dt.trip_date;

-- Query 3 (B-tree target): Pending payments ordered by payment_date DESC
EXPLAIN (ANALYZE, BUFFERS)
SELECT payment_id, participant_id, amount, payment_date
FROM payment
WHERE payment_status = 'pending'
  AND payment_date >= TIMESTAMP '2026-09-01 00:00:00'
ORDER BY payment_date DESC;
