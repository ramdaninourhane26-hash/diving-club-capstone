-- ============================================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Member B — Part 5: Indexing (B-Tree + GIN) & EXPLAIN (ANALYZE, BUFFERS)
-- File: postgres/05b_perf_after_B.sql
-- Execute AFTER 05a_perf_before_A.sql (or directly on diving_club)
-- ============================================================================

-- ----------------------------------------------------------------------------
-- 1. INDEX CREATION (B-Tree + GIN)
-- ----------------------------------------------------------------------------

-- GIN index on TEXT[] tags for fast array containment (@>) queries
CREATE INDEX IF NOT EXISTS idx_participant_tags_gin
    ON dive_participant USING GIN (tags);

-- GIN index on dive_site features (TEXT[])
CREATE INDEX IF NOT EXISTS idx_dive_site_features_gin
    ON dive_site USING GIN (features);

-- Composite B-Tree index for upcoming open trips lookup
CREATE INDEX IF NOT EXISTS idx_dive_trip_status_date
    ON dive_trip (status, trip_date);

-- Composite B-Tree index for trip capacity & attendance counts
CREATE INDEX IF NOT EXISTS idx_participant_trip_status
    ON dive_participant (trip_id, booking_status);

-- B-Tree index for pending/paid payment reporting
CREATE INDEX IF NOT EXISTS idx_payment_status_date
    ON payment (payment_status, payment_date);

-- Refresh planner statistics after index creation
ANALYZE dive_site;
ANALYZE dive_trip;
ANALYZE dive_participant;
ANALYZE payment;

-- ----------------------------------------------------------------------------
-- 2. PERFORMANCE QUERIES — EXPLAIN (ANALYZE, BUFFERS)
-- ----------------------------------------------------------------------------

-- Query 1 (GIN): Find all participants tagged with 'full_rental' and 'bapteme'
EXPLAIN (ANALYZE, BUFFERS)
SELECT participant_id, trip_id, diver_id, tags
FROM dive_participant
WHERE tags @> ARRAY['full_rental', 'bapteme'];

-- Query 2 (GIN): Find dive sites featuring 'reef'
EXPLAIN (ANALYZE, BUFFERS)
SELECT site_id, name, site_max_depth, features
FROM dive_site
WHERE features @> ARRAY['reef'];

-- Query 3 (B-Tree): List open trips sorted by date with confirmed participant count
EXPLAIN (ANALYZE, BUFFERS)
SELECT dt.trip_id, dt.trip_date, dt.trip_type, dt.capacity,
       COUNT(dp.participant_id) FILTER (WHERE dp.booking_status IN ('confirmed', 'attended')) AS booked
FROM dive_trip dt
LEFT JOIN dive_participant dp ON dp.trip_id = dt.trip_id
WHERE dt.status = 'open'
  AND dt.trip_date >= '2026-07-01'
GROUP BY dt.trip_id, dt.trip_date, dt.trip_type, dt.capacity
ORDER BY dt.trip_date;

-- Query 4 (B-Tree): Pending payments report
EXPLAIN (ANALYZE, BUFFERS)
SELECT payment_id, participant_id, amount, payment_date
FROM payment
WHERE payment_status = 'pending'
ORDER BY payment_date DESC;
-- ---------------------------------------------------------
-- 3. COMPARISON: SAME QUERIES AS MEMBER A (05a)
-- ---------------------------------------------------------

-- Same Query: booking_status
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM dive_participant
WHERE booking_status = 'cancelled';

-- Same Query: tags
EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM dive_participant
WHERE tags @> ARRAY['advanced'];