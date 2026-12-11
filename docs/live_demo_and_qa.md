# Live Demo Script & Oral Defense Q&A Guide

---

## Part 1 — Step-by-Step Live Demo Script (< 5 Minutes, PowerShell)

Run these commands from the project repository root (`diving-club-capstone/`) with `advdb-postgres` and `advdb-mongo` running and populated.

### Minute 0:00–0:45 — Verify Schema, Views & Materialized View
```powershell
docker exec -i advdb-postgres psql -U student -d diving_club -c "\dt" -c "\dv" -c "\dm" -c "REFRESH MATERIALIZED VIEW mv_monthly_trip_stats; SELECT * FROM mv_monthly_trip_stats ORDER BY trip_month DESC LIMIT 5;"
```
**Point out:** Exactly 12 normalized tables, `v_trip_participants` (`security_invoker = true`), and `mv_monthly_trip_stats` refreshing cleanly across 24 months.

### Minute 0:45-1:30 — Trigger Enforcement & `book_dive_trip` Concurrency Proof
First, show the prerequisite trigger rejecting an invalid enrollment (inside a `ROLLBACK` block so data stays clean):
```powershell
"BEGIN; INSERT INTO training_enrollment (enrollment_id, diver_id, target_level_id, instructor_id, start_date, status) VALUES (999, 9, 3, 1, CURRENT_DATE, 'ongoing'); ROLLBACK;" | docker exec -i advdb-postgres psql -U student -d diving_club
```
*(Expected: `ERROR: Enrollment rejected: diver 9 does not have the required prerequisite certificate`.)*

Next, demonstrate **2-session concurrency safety** on `trip_id = 10` (`capacity = 2`, 1 spot left). **Primary method (recommended): manual two-terminal demonstration** (most reliable for showing the lock/blocking behavior).

```powershell
# Terminal 1 (hold the transaction open)
docker exec -it advdb-postgres psql -U student -d diving_club
# Inside psql:
# BEGIN;
# CALL book_dive_trip(10, 4, 'tourist', 4500.00, 'cash');
# -- do not COMMIT yet (keep this transaction open while Terminal 2 runs)
```

```powershell
# Terminal 2 (while Terminal 1 is still open)
docker exec -it advdb-postgres psql -U student -d diving_club
# Inside psql:
# BEGIN;
# CALL book_dive_trip(10, 6, 'tourist', 4500.00, 'card');
# -- expected to block on the dive_trip row lock (FOR UPDATE) while Terminal 1 is uncommitted
```

```sql
-- Terminal 1 (after you confirm Terminal 2 is blocked): commit now to release the lock
COMMIT;
```

After Terminal 1 commits, Terminal 2 should unblock. The expected outcome is `ERROR: Trip ID 10 is full (2 / 2 spots taken).` After seeing that expected error, run `ROLLBACK;` in Terminal 2 to close the failed transaction cleanly.

```sql
-- Terminal 2 (after the expected over-capacity error): close the failed transaction
ROLLBACK;
```

This keeps the demo session clean after the expected rejection (it is not a runtime verification claim unless you execute and observe it).

**Optional alternative (PowerShell `Start-Job`, timing-sensitive):** convenient for a quick scripted run, but startup/scheduling timing can vary by machine. If Session 2 does not block before Session 1 commits, rerun the manual two-terminal demo.

```powershell
$j = Start-Job { "BEGIN; CALL book_dive_trip(10, 4, 'tourist', 4500.00, 'cash'); SELECT pg_sleep(3); COMMIT;" | docker exec -i advdb-postgres psql -U student -d diving_club }
Start-Sleep -Seconds 1
"BEGIN; CALL book_dive_trip(10, 6, 'tourist', 4500.00, 'card'); COMMIT;" | docker exec -i advdb-postgres psql -U student -d diving_club
Receive-Job $j -Wait -AutoRemoveJob
# Optional cleanup (run intentionally only if you executed the scripted demo above and want to reset trip 10):
# docker exec -i advdb-postgres psql -U student -d diving_club -c "DELETE FROM payment WHERE participant_id IN (SELECT participant_id FROM dive_participant WHERE trip_id = 10 AND diver_id = 4); DELETE FROM dive_participant WHERE trip_id = 10 AND diver_id = 4;"
```

**Point out (expected behavior):** Session 2 is expected to block on `SELECT ... FOR UPDATE`, then fail after Session 1 commits with `ERROR: Trip ID 10 is full (2 / 2 spots taken).` This describes the expected demo outcome; do not present it as runtime evidence unless the demo is actually executed and observed in the target environment. If you intentionally want to reset `trip_id = 10` after a demo run, use the same cleanup DELETE statements manually.

### Minute 1:30–2:30 — Row-Level Security (RLS) Live Proof
```powershell
@"
BEGIN;
SET LOCAL ROLE club_instructor;
SET LOCAL app.current_instructor_id = '1';
SELECT COUNT(*) AS instructor_1_visible FROM dive_participant;
SELECT COUNT(*) AS instructor_1_other_trips FROM dive_participant WHERE trip_id NOT IN (1, 3, 10);
ROLLBACK;

BEGIN;
SET LOCAL ROLE club_diver;
SET LOCAL app.current_diver_id = '1';
SELECT participant_id, trip_id, booking_status FROM dive_participant;
ROLLBACK;
"@ | docker exec -i advdb-postgres psql -U student -d diving_club
```
**Point out:** `instructor_1_other_trips = 0` (`FORCE ROW LEVEL SECURITY` blocks rows from other instructors), while `club_diver = 1` sees only their own booking.

### Minute 2:30–3:30 — MongoDB 10,000 Documents & Aggregation (`Q4` & `Q5`)
```powershell
Get-Content .\mongo\queries_B.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet diving_club'
```
**Point out:** `1,250` incident reports (`Q4`) and top 10 wildlife sightings aggregated across `10,000` documents using `$unwind` + `$group` + `$sort` (`Q5`).

### Minute 3:30–4:45 — Component C Index Proof (`EXPLAIN (ANALYZE, BUFFERS)`)
```powershell
@"
EXPLAIN (ANALYZE, BUFFERS)
SELECT participant_id, trip_id, diver_id, tags
FROM dive_participant
WHERE tags @> ARRAY['full_rental', 'bapteme'];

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
"@ | docker exec -i advdb-postgres psql -U student -d diving_club
```
**Point out:** `Bitmap Index Scan on idx_participant_tags_gin` (5.96x faster vs Seq Scan) and `Index Only Scan using idx_participant_trip_status` with `Heap Fetches: 0` (38.99x faster).

---

## Part 2 — Top 12 Oral Defense Questions & Crisp Answers

### 1. Why did you use `SELECT ... FOR UPDATE` in `book_dive_trip` instead of `SERIALIZABLE` isolation?
`SELECT ... FOR UPDATE` locks only the single target `dive_trip` row, serializing concurrent bookings for that specific trip while allowing bookings on all other trips to proceed in parallel with zero retry logic. `SERIALIZABLE` uses SIREAD locks across predicates and raises serialization failures (`40001`) that force application-level retry loops.

### 2. Why wasn't `UNIQUE (trip_id, diver_id)` enough to prevent overbooking?
`uq_trip_diver` only prevents the *same* diver from booking the same trip twice. It cannot stop **two different divers** (e.g., Diver 4 and Diver 6) from concurrently reading `1` booked spot out of `capacity = 2` and both inserting valid unique rows—resulting in 3 confirmed divers. Locking the parent `dive_trip` row closes that write-skew window.

### 3. Why did you intentionally exclude PostgreSQL table inheritance between `diver` and `instructor`?
In PostgreSQL, `INHERITS` does not automatically propagate `PRIMARY KEY`, `UNIQUE`, or `FOREIGN KEY` constraints to child tables, and foreign keys referencing a parent table do not match child rows. Keeping `diver` and `instructor` as separate 3NF tables with explicit `CHECK` constraints (`client_type`, `instructor_level`) guarantees strict PK/FK integrity across all 12 tables.

### 4. Why use `FORCE ROW LEVEL SECURITY` and `WITH (security_invoker = true)` on `v_trip_participants`?
Without `FORCE ROW LEVEL SECURITY`, a table owner (or role with `BYPASSRLS`) skips RLS policies. Without `WITH (security_invoker = true)` on `v_trip_participants`, PostgreSQL evaluates the view using the *view owner's* permissions, which would leak all participants to `club_instructor`. Setting `security_invoker = true` ensures RLS policies are evaluated against the calling role (`club_instructor`, `club_diver`, etc.).

### 5. What happens if `app.current_instructor_id` is unset or empty when `club_instructor` queries `dive_participant`?
Our policy uses `NULLIF(current_setting('app.current_instructor_id', true), '')::INT`. The second argument `true` (`missing_ok`) prevents an error when the GUC is unset, `NULLIF(..., '')` converts empty strings to `NULL`, and `dt.instructor_id = NULL` evaluates to `UNKNOWN` (fail-closed: **0 rows returned**, never leaking data).

### 6. Why put `trip_reports` in MongoDB instead of a `JSONB` column inside PostgreSQL?
PostgreSQL supports `JSONB` with GIN indexing and JSON path queries, so a `JSONB` column is technically viable. However, `trip_reports` are read as complete trip-level aggregates containing nested environmental objects and variable arrays (`wildlife_sightings`, `incident_logs`), so MongoDB fits better on **schema evolution**, **aggregation ergonomics** (`$unwind` → `$group` → `$sort` and native multikey array indexing), and **workload isolation** (keeping large semi-structured debrief documents out of PostgreSQL's ACID transactional heap and WAL).

### 7. How do you maintain consistency between PostgreSQL and MongoDB without cross-DB foreign keys?
MongoDB stores PostgreSQL's canonical IDs (`trip_id`, `site.site_id`, `instructor.instructor_id`, `participants_summary.diver_id`) along with immutable point-in-time snapshots (e.g. instructor name and site metadata at dive time). In production, an outbox table in PostgreSQL or CDC stream (Debezium) would propagate updates asynchronously.

### 8. How does a GIN index work on `dive_participant.tags`, and why does it slow down writes?
Unlike a B-tree (one index entry per row), a **GIN (Generalized Inverted Index)** extracts each element of `TEXT[]` (`'full_rental'`, `'bapteme'`, etc.) and maps each distinct key to a sorted list/tree of heap tuple pointers (posting lists). Every `INSERT` or `UPDATE` of `tags` must update multiple posting lists (partially buffered in GIN's `fastupdate` pending list), creating write amplification and blocking HOT updates.

### 9. In Query 2, why did `Index Only Scan` eliminate almost all heap accesses, and why did `VACUUM ANALYZE` matter?
An `Index Only Scan` can skip reading heap pages only if the index contains all required columns (`trip_id`, `booking_status`) **and** PostgreSQL's **Visibility Map** marks those heap pages as `all-visible`. Immediately after a bulk `INSERT`, `ANALYZE` updates statistics but does *not* update the Visibility Map—running `VACUUM ANALYZE` marks pages `all-visible` (yielding `Heap Fetches: 0` across 13,376 matched rows in our live run) and delivers a **38.99x** speedup.

### 10. Why did `payment` have `55 MB` of indexes for a `72 MB` table?
`payment` carries three B-tree indexes: `payment_pkey` (`24 MB`), `payment_participant_id_key` (`24 MB` enforcing the 1:1 `UNIQUE(participant_id)` constraint), and our Component C composite index `idx_payment_status_date` (`8,160 kB`). That illustrates why redundant or unused indexes are costly in OLTP tables.

### 11. Why does `idx_payment_status_date` include `payment_date DESC`, and how did it eliminate the `Sort` node?
Because Query 3 filters `payment_status = 'pending' AND payment_date >= '2026-09-01'` and orders by `payment_date DESC`, indexing `(payment_status, payment_date DESC)` stores all `'pending'` entries pre-sorted in descending date order. PostgreSQL simply performs a forward `Index Scan` (`8.604 ms` vs `113.867 ms`) without allocating sort memory or spawning parallel gather-merge workers.

### 12. How do you ensure `equipment_loan` cannot double-book an equipment item concurrently?
Two complementary layers: (1) `fn_validate_equipment_loan` locks the parent `equipment` row with `SELECT ... FOR UPDATE` and checks `condition = 'good'` and `next_inspection_date >= CURRENT_DATE`, and (2) the partial unique index `uq_equipment_active_loan ON equipment_loan (equipment_id) WHERE status = 'active'` guarantees at most one active loan per physical item at the storage-engine level.
