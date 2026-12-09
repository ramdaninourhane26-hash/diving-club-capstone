-- ============================================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Component C — Step C3: Add B-Tree & GIN Indexes + AFTER Tuning Measurements
-- File: postgres/05b_perf_after.sql
-- Execute AFTER 05a_perf_volume_and_before.sql
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. CREATE PERFORMANCE INDEXES (GIN + Composite B-Tree)
-- ----------------------------------------------------------------------------

-- GIN index on dive_participant.tags (TEXT[]) for @> containment queries
CREATE INDEX IF NOT EXISTS idx_participant_tags_gin
    ON dive_participant USING GIN (tags);

-- GIN index on dive_site.features (TEXT[]) for @> containment queries
CREATE INDEX IF NOT EXISTS idx_dive_site_features_gin
    ON dive_site USING GIN (features);

-- Composite B-Tree index for filtering trips by status and date range
CREATE INDEX IF NOT EXISTS idx_dive_trip_status_date
    ON dive_trip (status, trip_date);

-- Composite B-Tree index for joining & filtering participants per trip
CREATE INDEX IF NOT EXISTS idx_participant_trip_status
    ON dive_participant (trip_id, booking_status);

-- Composite B-Tree index for pending/paid payment queries sorted by payment_date DESC
CREATE INDEX IF NOT EXISTS idx_payment_status_date
    ON payment (payment_status, payment_date DESC);

-- Refresh planner statistics after index creation
VACUUM ANALYZE dive_site;
VACUUM ANALYZE dive_trip;
VACUUM ANALYZE dive_participant;
VACUUM ANALYZE payment;
CHECKPOINT;

-- ----------------------------------------------------------------------------
-- 2. AFTER-INDEX MEASUREMENTS: EXPLAIN (ANALYZE, BUFFERS) FOR SAME 3 QUERIES
-- ----------------------------------------------------------------------------

-- Query 1 (GIN): Array containment search on dive_participant.tags
EXPLAIN (ANALYZE, BUFFERS)
SELECT participant_id, trip_id, diver_id, tags
FROM dive_participant
WHERE tags @> ARRAY['full_rental', 'bapteme'];

-- Query 2 (Composite B-Tree): Open trips in date range + confirmed count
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

-- Query 3 (B-Tree): Pending payments ordered by payment_date DESC
EXPLAIN (ANALYZE, BUFFERS)
SELECT payment_id, participant_id, amount, payment_date
FROM payment
WHERE payment_status = 'pending'
  AND payment_date >= TIMESTAMP '2026-09-01 00:00:00'
ORDER BY payment_date DESC;

-- ----------------------------------------------------------------------------
-- 3. STORAGE & INDEX TRADE-OFF METRICS
-- ----------------------------------------------------------------------------
SELECT
    relname AS table_name,
    pg_size_pretty(pg_relation_size(oid))       AS table_heap_size,
    pg_size_pretty(pg_indexes_size(oid))        AS all_indexes_size,
    pg_size_pretty(pg_total_relation_size(oid)) AS total_relation_size
FROM pg_class
WHERE relname IN ('diver', 'dive_site', 'dive_trip', 'dive_participant', 'payment')
  AND relkind = 'r'
ORDER BY pg_total_relation_size(oid) DESC;

SELECT
    t.relname AS table_name,
    i.relname AS index_name,
    am.amname AS index_type,
    pg_size_pretty(pg_relation_size(i.oid)) AS index_size
FROM pg_index ix
JOIN pg_class t ON t.oid = ix.indrelid
JOIN pg_class i ON i.oid = ix.indexrelid
JOIN pg_am am ON am.oid = i.relam
WHERE t.relname IN ('dive_site', 'dive_trip', 'dive_participant', 'payment')
ORDER BY t.relname, pg_relation_size(i.oid) DESC;
