# Component C — PostgreSQL Performance & Tuning Report

This report documents the Component C `EXPLAIN (ANALYZE, BUFFERS)` performance study for PostgreSQL 18 (`advdb-postgres`, database `diving_club`) before and after adding targeted GIN and composite B-tree indexes.

- **Before-index script (scripted `EXPLAIN (ANALYZE, BUFFERS)` commands):** [05a_perf_volume_and_before.sql](../postgres/05a_perf_volume_and_before.sql)
- **After-index script (scripted `EXPLAIN (ANALYZE, BUFFERS)` commands):** [05b_perf_after.sql](../postgres/05b_perf_after.sql)
- **Evidence note:** The tables below summarize benchmark metrics recorded for this project run (execution times, buffer counts, and plan highlights). Raw `EXPLAIN (ANALYZE, BUFFERS)` output text is not stored as a separate artifact in this repository; rerun `05a`/`05b` on the standard lab environment to reproduce and capture full plans.

---

## 1. Benchmark Dataset Volume

All hand-written seed records from `02a_seed_A.sql` and `02b_seed_B.sql` were preserved, and the main entities and event tables were scaled using `generate_series` with all `CHECK` and `UNIQUE` constraints intact (only `trg_validate_participant_buddy` was temporarily disabled during the bulk `dive_participant` insert where `buddy_diver_id IS NULL`, then immediately re-enabled):

| Table | Role in Benchmark | Total Row Count |
|---|---|---:|
| `diver` | Core entity | 10,000 |
| `dive_trip` | Core entity | 20,000 |
| `dive_participant` | Main event table (tuned) | 1,100,015 |
| `payment` | Main event table (tuned) | 1,100,015 |

Both scripts ran `VACUUM ANALYZE` and `CHECKPOINT` before measurements so planner statistics and the Visibility Map were up to date and bulk-write dirty buffers did not skew read timings.

**Materialized view note:** `mv_monthly_trip_stats` (created in `04a_views_roles_A.sql`) is not refreshed by `05a`/`05b`. After the bulk load, refresh it before using it for monthly statistics:

```sql
REFRESH MATERIALIZED VIEW mv_monthly_trip_stats;
```

---

## 2. Target Indexes Created

| Index | Table | Type | Columns / Purpose |
|---|---|---|---|
| `idx_participant_tags_gin` | `dive_participant` | GIN | `(tags)` — accelerates `TEXT[]` containment (`@>`) queries |
| `idx_dive_site_features_gin` | `dive_site` | GIN | `(features)` — accelerates `TEXT[]` containment (`@>`) on site features |
| `idx_dive_trip_status_date` | `dive_trip` | Composite B-tree | `(status, trip_date)` — filters open trips in a date range |
| `idx_participant_trip_status` | `dive_participant` | Composite B-tree | `(trip_id, booking_status)` — enables `Index Only Scan` for per-trip booking counts |
| `idx_payment_status_date` | `payment` | Composite B-tree | `(payment_status, payment_date DESC)` — avoids sorting for pending payment reports |

---

## 3. Before vs. After Comparison

| Query | Plan Before | Time Before | Buffers Before | Plan After | Time After | Buffers After | Speedup |
|---|---|---:|---:|---|---:|---:|---:|
| **Q1: Array tag containment** (`tags @> ARRAY['full_rental', 'bapteme']`, 2,202 rows) | `Gather` + `Parallel Seq Scan` on `dive_participant` | **516.004 ms** | `shared hit=9471 read=7482` (**16,953** blocks) | `Bitmap Heap Scan` + `Bitmap Index Scan` (`idx_participant_tags_gin`) | **59.613 ms** | `shared hit=1309 read=960` (**2,269** blocks) | **8.66x** (-88.4% time, -86.6% buffers) |
| **Q2: Open trips + confirmed count** (`dt.status = 'open'` in `[2026-06-01, 2026-09-01)`, 248 trips / 13,376 rows) | `Hash Right Join` (`Seq Scan` on `dive_participant` + `Seq Scan` on `dive_trip`) | **425.444 ms** | `shared hit=9696 read=7196` (**16,892** blocks) | `Nested Loop Left Join` (`Bitmap Index Scan` on `idx_dive_trip_status_date` + `Index Only Scan` on `idx_participant_trip_status`, `Heap Fetches: 0`) | **10.352 ms** | `shared hit=769 read=155` (**924** blocks) | **41.10x** (-97.6% time, -94.5% buffers) |
| **Q3: Pending payments sorted** (`payment_status = 'pending' AND payment_date >= '2026-09-01' ORDER BY payment_date DESC`, 3,142 rows) | `Gather Merge` + `Sort` + `Parallel Seq Scan` on `payment` | **139.738 ms** | `shared hit=4756 read=4562` (**9,318** blocks) | `Index Scan` (`idx_payment_status_date`, zero Sort) | **12.068 ms** | `shared hit=2022 read=1126` (**3,148** blocks) | **11.58x** (-91.4% time, -66.2% buffers) |

---

## 4. Reported Execution Plan Highlights

### Query 1 — GIN Index on `dive_participant.tags`
- **Before:** `Parallel Seq Scan on dive_participant` scanned all 1,100,015 rows (365,938 removed per worker across 3 processes) in **516.004 ms**.
- **After:** `Bitmap Index Scan on idx_participant_tags_gin` visited only **68** index buffers to locate all 2,202 matching tuples, followed by a `Bitmap Heap Scan` over **2,201** exact heap blocks in **59.613 ms**.

### Query 2 — Composite B-Trees + `Index Only Scan`
- **Before:** Without `idx_dive_trip_status_date` and `idx_participant_trip_status`, PostgreSQL performed a full `Seq Scan on dive_trip` (19,752 rows removed) and a full `Seq Scan on dive_participant` (1,100,015 rows) in a `Hash Right Join`, taking **425.444 ms**.
- **After:** `Bitmap Index Scan` on `idx_dive_trip_status_date` found the 248 open trips using just **3** index blocks, and `Index Only Scan using idx_participant_trip_status` counted confirmed/attended bookings with **`Heap Fetches: 0`** (enabled by `VACUUM ANALYZE` updating the Visibility Map), cutting execution time to **10.352 ms**.

### Query 3 — Composite B-Tree `(payment_status, payment_date DESC)`
- **Before:** `Parallel Seq Scan on payment` filtered out ~365,624 rows per worker and required an explicit `Sort` + `Gather Merge`, taking **139.738 ms**.
- **After:** `Index Scan using idx_payment_status_date` read the 3,142 matching rows already ordered by `payment_date DESC`, eliminating the `Sort` node completely and finishing in **12.068 ms**.

---

## 5. Storage & Index Trade-Off Analysis

Measured relation and index sizes from `pg_relation_size` / `pg_indexes_size` / `pg_total_relation_size`:

| Table | Heap Size | Total Index Size | Total Relation Size | Index-to-Heap Ratio |
|---|---:|---:|---:|---:|
| `dive_participant` | 130 MB | 62 MB | 192 MB | 47.7% |
| `payment` | 72 MB | 55 MB | 127 MB | 76.4% |
| `dive_trip` | 1,800 kB | 664 kB | 2,496 kB | 36.9% |
| `diver` | 1,096 kB | 1,104 kB | 2,232 kB | 100.7% |
| `dive_site` | 8,192 bytes | 48 kB | 96 kB | — |

### Per-Index Breakdown

| Table | Index Name | Type | Size | Notes |
|---|---|---|---:|---|
| `dive_participant` | `uq_trip_diver` | `btree` | 28 MB | Unique constraint `(trip_id, diver_id)` |
| `dive_participant` | `dive_participant_pkey` | `btree` | 24 MB | Primary key `(participant_id)` |
| `dive_participant` | `idx_participant_trip_status` | `btree` | 8,056 kB | Added in Component C |
| `dive_participant` | `idx_participant_tags_gin` | `gin` | 2,528 kB | Added in Component C |
| `payment` | `payment_participant_id_key` | `btree` | 24 MB | Unique constraint `(participant_id)` |
| `payment` | `payment_pkey` | `btree` | 24 MB | Primary key `(payment_id)` |
| `payment` | `idx_payment_status_date` | `btree` | 8,160 kB | Added in Component C |
| `dive_trip` | `dive_trip_pkey` | `btree` | 456 kB | Primary key `(trip_id)` |
| `dive_trip` | `idx_dive_trip_status_date` | `btree` | 208 kB | Added in Component C |
| `dive_site` | `dive_site_pkey` / `dive_site_name_key` / `idx_dive_site_features_gin` | `btree` / `gin` | 16 kB each | 6 reference rows |

### Write-Amplification & Maintenance Trade-Offs

1. **Storage overhead:** On `dive_participant` (130 MB heap), indexes add 62 MB (of which the new Component C indexes account for ~10.6 MB: 8,056 kB B-tree + 2,528 kB GIN). On `payment` (72 MB heap), `idx_payment_status_date` adds 8,160 kB on top of the 48 MB used by PK/FK uniqueness indexes.
2. **Write amplification on `INSERT` / `UPDATE` / `DELETE`:** Every `INSERT` into `dive_participant` must now update 4 indexes instead of 2, and any `UPDATE` touching `tags` or `booking_status` prevents HOT (Heap-Only Tuple) updates, requiring index entries to be updated across all affected indexes.
3. **GIN index cost (`idx_participant_tags_gin`):** Unlike a B-tree (one entry per row), a **GIN (Generalized Inverted Index)** indexes every distinct element inside `tags TEXT[]` (`'full_rental'`, `'bapteme'`, `'p1_course'`, etc.) into posting lists/trees. Even though the resulting index is compact (`2,528 kB` because the vocabulary of tags is small), each array element triggers a posting-list update on insert/update (partially mitigated by PostgreSQL's `fastupdate` pending list, which then amortizes flushes during `VACUUM` or page spills). Therefore, GIN should only be added to array columns with genuine `@>` / `&&` read workloads, not blindly on write-heavy tables.
