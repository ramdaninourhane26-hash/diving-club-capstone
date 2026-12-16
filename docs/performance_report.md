# Component C — PostgreSQL Performance & Tuning Report

This report documents the live `EXPLAIN (ANALYZE, BUFFERS)` performance study executed on PostgreSQL 18 (`advdb-postgres`, verification database `diving_club_verify`) before and after adding targeted GIN and composite B-tree indexes.

- **Before-index script:** [05a_perf_volume_and_before.sql](../postgres/05a_perf_volume_and_before.sql)
- **After-index script:** [05b_perf_after.sql](../postgres/05b_perf_after.sql)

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

**Materialized view note:** `mv_monthly_trip_stats` (created in `04a_views_roles_A.sql`) is not refreshed by `05a`/`05b`. After the bulk load, `REFRESH MATERIALIZED VIEW mv_monthly_trip_stats;` was executed and verified (`24` monthly rows).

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
| **Q1: Array tag containment** (`tags @> ARRAY['full_rental', 'bapteme']`, 2,202 rows) | `Gather` + `Parallel Seq Scan` on `dive_participant` | **299.509 ms** | `shared hit=9477 read=7476` (**16,953** blocks) | `Bitmap Heap Scan` + `Bitmap Index Scan` (`idx_participant_tags_gin`) | **50.231 ms** | `shared hit=1352 read=917` (**2,269** blocks) | **5.96x** (-83.2% time, -86.6% buffers) |
| **Q2: Open trips + confirmed count** (`dt.status = 'open' AND dt.trip_date >= TIMESTAMP '2026-06-01 00:00:00' AND dt.trip_date < TIMESTAMP '2026-09-01 00:00:00'`, 248 trips / 13,376 rows) | `Hash Right Join` (`Seq Scan` on `dive_participant` + `Seq Scan` on `dive_trip`) | **392.255 ms** | `shared hit=9703 read=7189` (**16,892** blocks) | `Nested Loop Left Join` (`Bitmap Index Scan` on `idx_dive_trip_status_date` + `Index Only Scan` on `idx_participant_trip_status`, `Heap Fetches: 0`) | **10.061 ms** | `shared hit=716 read=207` (**923** blocks) | **38.99x** (-97.4% time, -94.5% buffers) |
| **Q3: Pending payments sorted** (`payment_status = 'pending' AND payment_date >= '2026-09-01' ORDER BY payment_date DESC`, 3,142 rows) | `Gather Merge` + `Sort` + `Parallel Seq Scan` on `payment` | **113.867 ms** | `shared hit=4776 read=4542` (**9,318** blocks) | `Index Scan` (`idx_payment_status_date`, zero Sort) | **8.604 ms** | `shared hit=1962 read=1186` (**3,148** blocks) | **13.23x** (-92.4% time, -66.2% buffers) |

---

## 4. Exact Benchmark Queries & Raw `EXPLAIN (ANALYZE, BUFFERS)` Plans

### Query 1 — GIN Index on `dive_participant.tags`
```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT participant_id, trip_id, diver_id, tags
FROM dive_participant
WHERE tags @> ARRAY['full_rental', 'bapteme'];
```

**Before Indexing:**
```text
 Gather  (cost=1000.00..27903.14 rows=45069 width=60) (actual time=0.762..297.670 rows=2202.00 loops=1)
   Workers Planned: 2
   Workers Launched: 2
   Buffers: shared hit=9477 read=7476
   ->  Parallel Seq Scan on dive_participant  (cost=0.00..22396.24 rows=18779 width=60) (actual time=1.068..259.228 rows=734.00 loops=3)
         Filter: (tags @> '{full_rental,bapteme}'::text[])
         Rows Removed by Filter: 365938
         Buffers: shared hit=9477 read=7476
 Planning:
   Buffers: shared hit=10 dirtied=1
 Planning Time: 0.177 ms
 Execution Time: 299.509 ms
```

**After Indexing (`idx_participant_tags_gin`):**
```text
 Bitmap Heap Scan on dive_participant  (cost=482.40..17707.40 rows=44640 width=60) (actual time=26.460..49.938 rows=2202.00 loops=1)
   Recheck Cond: (tags @> '{full_rental,bapteme}'::text[])
   Heap Blocks: exact=2201
   Buffers: shared hit=1352 read=917
   ->  Bitmap Index Scan on idx_participant_tags_gin  (cost=0.00..471.24 rows=44640 width=0) (actual time=25.871..25.872 rows=2202.00 loops=1)
         Index Cond: (tags @> '{full_rental,bapteme}'::text[])
         Index Searches: 1
         Buffers: shared hit=68
 Planning:
   Buffers: shared hit=30
 Planning Time: 0.304 ms
 Execution Time: 50.231 ms
```

### Query 2 — Composite B-Trees (`idx_dive_trip_status_date` + `idx_participant_trip_status`)
```sql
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
```

**Before Indexing:**
```text
 Sort  (cost=31249.01..31249.63 rows=250 width=34) (actual time=392.144..392.166 rows=248.00 loops=1)
   Sort Key: dt.trip_date
   Sort Method: quicksort  Memory: 38kB
   Buffers: shared hit=9703 read=7189
   ->  HashAggregate  (cost=31236.55..31239.05 rows=250 width=34) (actual time=391.938..391.998 rows=248.00 loops=1)
         Group Key: dt.trip_id
         Batches: 1  Memory Usage: 56kB
         Buffers: shared hit=9703 read=7189
         ->  Hash Right Join  (cost=578.12..31133.43 rows=13750 width=35) (actual time=6.440..381.823 rows=13376.00 loops=1)
               Hash Cond: (dp.trip_id = dt.trip_id)
               Buffers: shared hit=9703 read=7189
               ->  Seq Scan on dive_participant dp  (cost=0.00..27667.15 rows=1100015 width=13) (actual time=0.314..166.901 rows=1100015.00 loops=1)
                     Buffers: shared hit=9478 read=7189
               ->  Hash  (cost=575.00..575.00 rows=250 width=26) (actual time=6.111..6.112 rows=248.00 loops=1)
                     Buckets: 1024  Batches: 1  Memory Usage: 24kB
                     Buffers: shared hit=225
                     ->  Seq Scan on dive_trip dt  (cost=0.00..575.00 rows=250 width=26) (actual time=0.019..5.882 rows=248.00 loops=1)
                           Filter: ((trip_date >= '2026-06-01 00:00:00'::timestamp without time zone) AND (trip_date < '2026-09-01 00:00:00'::timestamp without time zone) AND ((status)::text = 'open'::text))
                           Rows Removed by Filter: 19752
                           Buffers: shared hit=225
 Planning:
   Buffers: shared hit=83 read=11
 Planning Time: 1.062 ms
 Execution Time: 392.255 ms
```

**After Indexing (`idx_dive_trip_status_date` + `idx_participant_trip_status`):**
```text
 Sort  (cost=1739.86..1740.49 rows=250 width=34) (actual time=9.986..10.003 rows=248.00 loops=1)
   Sort Key: dt.trip_date
   Sort Method: quicksort  Memory: 38kB
   Buffers: shared hit=716 read=207
   ->  HashAggregate  (cost=1727.40..1729.90 rows=250 width=34) (actual time=9.863..9.917 rows=248.00 loops=1)
         Group Key: dt.trip_id
         Batches: 1  Memory Usage: 56kB
         Buffers: shared hit=716 read=207
         ->  Nested Loop Left Join  (cost=7.90..1624.28 rows=13750 width=35) (actual time=0.117..6.155 rows=13376.00 loops=1)
               Buffers: shared hit=716 read=207
               ->  Bitmap Heap Scan on dive_trip dt  (cost=7.47..247.28 rows=250 width=26) (actual time=0.105..0.884 rows=248.00 loops=1)
                     Recheck Cond: (((status)::text = 'open'::text) AND (trip_date >= '2026-06-01 00:00:00'::timestamp without time zone) AND (trip_date < '2026-09-01 00:00:00'::timestamp without time zone))
                     Heap Blocks: exact=53
                     Buffers: shared hit=1 read=55
                     ->  Bitmap Index Scan on idx_dive_trip_status_date  (cost=0.00..7.41 rows=250 width=0) (actual time=0.039..0.039 rows=248.00 loops=1)
                           Index Cond: (((status)::text = 'open'::text) AND (trip_date >= '2026-06-01 00:00:00'::timestamp without time zone) AND (trip_date < '2026-09-01 00:00:00'::timestamp without time zone))
                           Index Searches: 1
                           Buffers: shared read=3
               ->  Index Only Scan using idx_participant_trip_status on dive_participant dp  (cost=0.43..4.96 rows=55 width=13) (actual time=0.003..0.013 rows=53.93 loops=248)
                     Index Cond: (trip_id = dt.trip_id)
                     Heap Fetches: 0
                     Index Searches: 248
                     Buffers: shared hit=715 read=152
 Planning:
   Buffers: shared hit=99 read=13 dirtied=2
 Planning Time: 0.699 ms
 Execution Time: 10.061 ms
```

### Query 3 — Composite B-Tree `(payment_status, payment_date DESC)`
```sql
EXPLAIN (ANALYZE, BUFFERS)
SELECT payment_id, participant_id, amount, payment_date
FROM payment
WHERE payment_status = 'pending'
  AND payment_date >= TIMESTAMP '2026-09-01 00:00:00'
ORDER BY payment_date DESC;
```

**Before Indexing:**
```text
 Gather Merge  (cost=17178.39..17503.80 rows=2794 width=21) (actual time=103.258..113.597 rows=3142.00 loops=1)
   Workers Planned: 2
   Workers Launched: 2
   Buffers: shared hit=4776 read=4542
   ->  Sort  (cost=16178.37..16181.28 rows=1164 width=21) (actual time=74.440..74.539 rows=1047.33 loops=3)
         Sort Key: payment_date DESC
         Sort Method: quicksort  Memory: 103kB
         Buffers: shared hit=4776 read=4542
         Worker 0:  Sort Method: quicksort  Memory: 60kB
         Worker 1:  Sort Method: quicksort  Memory: 57kB
         ->  Parallel Seq Scan on payment  (cost=0.00..16119.09 rows=1164 width=21) (actual time=0.690..73.345 rows=1047.33 loops=3)
               Filter: ((payment_date >= '2026-09-01 00:00:00'::timestamp without time zone) AND ((payment_status)::text = 'pending'::text))
               Rows Removed by Filter: 365624
               Buffers: shared hit=4703 read=4541
 Planning:
   Buffers: shared hit=13
 Planning Time: 0.280 ms
 Execution Time: 113.867 ms
```

**After Indexing (`idx_payment_status_date`):**
```text
 Index Scan using idx_payment_status_date on payment  (cost=0.43..5645.36 rows=2768 width=21) (actual time=0.047..8.392 rows=3142.00 loops=1)
   Index Cond: (((payment_status)::text = 'pending'::text) AND (payment_date >= '2026-09-01 00:00:00'::timestamp without time zone))
   Index Searches: 1
   Buffers: shared hit=1962 read=1186
 Planning:
   Buffers: shared hit=28 dirtied=2
 Planning Time: 0.174 ms
 Execution Time: 8.604 ms
```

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
