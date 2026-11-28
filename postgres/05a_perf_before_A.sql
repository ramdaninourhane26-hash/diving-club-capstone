
-- =========================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Member A - Part 5: Performance BEFORE Indexes
-- 10,000 benchmark divers x 10 benchmark trips
-- Total: 100,000 participants
-- =========================================================

-- STEP 1: Generate benchmark divers and trips
WITH params AS MATERIALIZED (
    SELECT
        COALESCE(MAX(diver_id), 0) + 1 AS first_diver_id,
        (SELECT MIN(site_id) FROM dive_site) AS site_id,
        (SELECT MIN(instructor_id) FROM instructor) AS instructor_id
    FROM diver
),
new_divers AS (
    INSERT INTO diver (
        diver_id,
        full_name,
        email,
        phone,
        birth_date,
        client_type,
        membership_date,
        status
    )
    SELECT
        p.first_diver_id + g - 1,
        'Benchmark Diver ' || g,
        'benchmark_diver_' || g || '@example.test',
        '055' || LPAD(g::text, 8, '0'),
        DATE '1990-01-01' + (g % 9000),
        'tourist',
        NULL,
        'active'
    FROM params p
    CROSS JOIN generate_series(1, 10000) AS g
    RETURNING diver_id
),
new_trips AS (
    INSERT INTO dive_trip (
        site_id,
        instructor_id,
        trip_date,
        trip_type,
        target_level_id,
        planned_max_depth,
        capacity,
        status
    )
    SELECT
        p.site_id,
        p.instructor_id,
        TIMESTAMP '2099-01-01 09:00:00'
            + (g - 1) * INTERVAL '1 day',
        'exploration',
        NULL,
        10,
        10000,
        'open'
    FROM params p
    CROSS JOIN generate_series(1, 10) AS g
    RETURNING trip_id
)
-- STEP 2: Generate 100,000 participants
INSERT INTO dive_participant (
    trip_id,
    diver_id,
    booking_status,
    role,
    tags
)
SELECT
    t.trip_id,
    d.diver_id,
    CASE
        WHEN (d.diver_id % 10) = 0 THEN 'cancelled'
        WHEN (d.diver_id % 10) = 1 THEN 'attended'
        ELSE 'confirmed'
    END,
    'certified_diver',
    CASE
        WHEN (d.diver_id % 3) = 0
            THEN ARRAY['advanced', 'night']
        WHEN (d.diver_id % 3) = 1
            THEN ARRAY['beginner', 'reef']
        ELSE ARRAY['deep', 'wreck']
    END
FROM new_trips t
CROSS JOIN new_divers d;

-- STEP 3: Update statistics
ANALYZE dive_participant;
ANALYZE diver;
ANALYZE dive_trip;

-- STEP 4: Performance tests BEFORE indexes

-- Query 1: Search participants by trip
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM dive_participant
WHERE trip_id = (SELECT MAX(trip_id) FROM dive_trip);

-- Query 2: Search cancelled participants
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM dive_participant
WHERE booking_status = 'cancelled';

-- Query 3: Search participants by tags
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM dive_participant
WHERE tags @> ARRAY['advanced'];

-- Query 4: Join participants with divers
EXPLAIN (ANALYZE, BUFFERS)
SELECT
    dp.participant_id,
    d.full_name,
    dp.booking_status
FROM dive_participant dp
JOIN diver d
    ON dp.diver_id = d.diver_id
WHERE dp.trip_id = (SELECT MAX(trip_id) FROM dive_trip);
