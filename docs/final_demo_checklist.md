# Final Demo Checklist — Diving Club Capstone

**Project:** Diving Club Management System (PostgreSQL + MongoDB)
**Purpose:** Step-by-step live demo checklist for the final defense.
**Safety note:** Verification was executed non-destructively on `diving_club_verify` (PostgreSQL 18) and `diving_club` (MongoDB 8). Avoid destructive commands (`docker compose down -v`) unless intentionally resetting the lab.

---

## Status legend (for this checklist)

- **DONE (verified live):** Executed and observed in `advdb-postgres` (`diving_club_verify`) or `advdb-mongo`.
- **DONE (static):** Documented/verified from repository files.
- **RUNTIME REQUIRED (for live defense):** Steps to re-run during the live oral demo.
- **OPTIONAL:** Helpful but not required by the assignment.

---

## 1) Preconditions (before demo)

### Required environment
- [x] **DONE (verified live)** — Standard course Docker lab environment is available.
- [x] **DONE (verified live)** — Containers are running: `advdb-postgres` and `advdb-mongo`.
- [x] **DONE (verified live)** — Repository root: `diving-club-capstone/`.

### Required database state
- [x] **DONE (verified live)** — PostgreSQL pipeline (`01a`–`04b`, `05a`–`05b`) verified on `diving_club_verify` (`0` errors); `diving_club` left untouched.
- [x] **DONE (verified live)** — MongoDB database `diving_club` contains `10,000` documents in `trip_reports` with 4 indexes.
- [x] **DONE (verified live)** — `trip_id = 10` concurrency test (`capacity = 2`, 1 spot left) verified on `diving_club_verify`.

### Evidence/state caution
- [x] **DONE (verified live)** — Full raw `EXPLAIN (ANALYZE, BUFFERS)` plans and sizes are stored in `docs/performance_report.md`.
- [ ] **RUNTIME REQUIRED (for live defense)** — Re-verify on `diving_club` (or `diving_club_verify`) immediately before the oral presentation.

---

## 2) PostgreSQL setup order (clean rebuild)

> **Data-changing commands below** (marked). Run only when intentionally preparing a demo environment.

### 2.1 Standard lab clean rebuild (Docker Compose) — **DATA-CHANGING / DESTRUCTIVE TO VOLUMES**
- [ ] **RUNTIME REQUIRED** — Run from the directory containing the official course Docker Compose configuration (location not stored in this repo).

```powershell
# DATA-CHANGING / DESTRUCTIVE (deletes Docker volumes and DB data)
docker compose down -v
docker compose up -d
```

### 2.2 Recreate PostgreSQL database — **DATA-CHANGING**
```powershell
# DATA-CHANGING (drops/recreates database)
docker exec -i advdb-postgres psql -U student -d advdb -v ON_ERROR_STOP=1 -c "DROP DATABASE IF EXISTS diving_club WITH (FORCE);" -c "CREATE DATABASE diving_club;"
```

### 2.3 Run PostgreSQL scripts in order — **DATA-CHANGING**
```powershell
# DATA-CHANGING (creates schema/data/objects and loads bulk data)
$scripts = @(
    "01a_schema_A.sql",
    "01b_schema_B.sql",
    "02a_seed_A.sql",
    "02b_seed_B.sql",
    "03a_logic_A.sql",
    "03b_logic_B.sql",
    "04a_views_roles_A.sql",
    "04b_rls_concurrency_B.sql",
    "05a_perf_volume_and_before.sql",
    "05b_perf_after.sql"
)
foreach ($s in $scripts) {
    Write-Host "Running $s..."
    Get-Content ".\postgres\$s" | docker exec -i advdb-postgres psql -U student -d diving_club -v ON_ERROR_STOP=1
    if ($LASTEXITCODE -ne 0) { throw "Failed on $s" }
}
```

**Notes:**
- `05a` and `05b` are heavy (bulk data + performance study). Run when you need the full performance demo.
- After `05a/05b`, refresh the materialized view before showing monthly stats (see section 5).

---

## 3) MongoDB setup order

### 3.1 Seed MongoDB trip reports — **DATA-CHANGING**
```powershell
# DATA-CHANGING (drops/recreates trip_reports and inserts 10,000 documents)
Get-Content .\mongo\01_seed_trip_reports.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet diving_club'
```

### 3.2 Run MongoDB queries (Q1-Q5) — **READ-ONLY (query/demo)**
```powershell
# READ-ONLY
Get-Content .\mongo\queries_A.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet diving_club'
Get-Content .\mongo\queries_B.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet diving_club'
```

---

## 4) Verification commands (safe checks)

### PostgreSQL structure checks — **READ-ONLY**
```powershell
docker exec -i advdb-postgres psql -U student -d diving_club -c "\dt"
docker exec -i advdb-postgres psql -U student -d diving_club -c "\dv"
docker exec -i advdb-postgres psql -U student -d diving_club -c "\dm"
docker exec -i advdb-postgres psql -U student -d diving_club -c "\df"
```

### PostgreSQL row counts (after bulk load) — **READ-ONLY**
```powershell
docker exec -i advdb-postgres psql -U student -d diving_club -c "SELECT 'diver' t, COUNT(*) FROM diver UNION ALL SELECT 'dive_trip', COUNT(*) FROM dive_trip UNION ALL SELECT 'dive_participant', COUNT(*) FROM dive_participant UNION ALL SELECT 'payment', COUNT(*) FROM payment;"
```

### MongoDB checks — **READ-ONLY**
```powershell
docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet diving_club --eval "db.trip_reports.countDocuments()"'
docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet diving_club --eval "printjson(db.trip_reports.getIndexes())"'
```

---

## 5) Materialized view refresh (after bulk load)

### Refresh command — **DATA-CHANGING (refreshes MV data snapshot)**
```powershell
# DATA-CHANGING (updates materialized view contents)
docker exec -i advdb-postgres psql -U student -d diving_club -c "REFRESH MATERIALIZED VIEW mv_monthly_trip_stats;"
```

### Demo query — **READ-ONLY**
```powershell
docker exec -i advdb-postgres psql -U student -d diving_club -c "SELECT * FROM mv_monthly_trip_stats ORDER BY trip_month DESC LIMIT 5;"
```

**Observed result (verified live on `diving_club_verify`):** `REFRESH MATERIALIZED VIEW mv_monthly_trip_stats;` succeeded and returned **24** monthly rows after `05a`/`05b`.

---

## 6) Concurrency demonstration (booking overbooking prevention)

### Goal
Show that `book_dive_trip` prevents overbooking on the same trip using row locking (`SELECT ... FOR UPDATE`).

### Preconditions
- [ ] **RUNTIME REQUIRED** — Freshly seeded state.
- [ ] **RUNTIME REQUIRED** — `trip_id = 10` has `capacity = 2` and 1 confirmed participant (1 spot left).

### Manual two-terminal demo (PRIMARY) — **DATA-CHANGING (transactional)**
**Terminal 1 (open transaction, do not commit yet):**
```powershell
# DATA-CHANGING (opens transaction / inserts booking+payment if committed)
docker exec -it advdb-postgres psql -U student -d diving_club
# BEGIN;
# CALL book_dive_trip(10, 4, 'tourist', 4500.00, 'cash');
# -- keep transaction open
```

**Terminal 2 (while Terminal 1 is open):**
```powershell
# DATA-CHANGING (transaction attempt)
docker exec -it advdb-postgres psql -U student -d diving_club
# BEGIN;
# CALL book_dive_trip(10, 6, 'tourist', 4500.00, 'card');
# -- expected to block while Terminal 1 holds FOR UPDATE lock
```

**Terminal 1 (after Terminal 2 is blocked):**
```sql
COMMIT; -- DATA-CHANGING
```

**Terminal 2 (after unblock / expected error):**
```sql
ROLLBACK; -- closes transaction cleanly after expected error
```

**Expected result (if executed):**
- Terminal 1 booking succeeds.
- Terminal 2 blocks, then fails with: `Trip ID 10 is full (2 / 2 spots taken).`
- Final confirmed count for trip 10 remains 2.

### Optional cleanup (ONLY if you intentionally want to reset demo state) — **DATA-CHANGING / OPTIONAL**
```powershell
# DATA-CHANGING (optional reset) — run intentionally only
# docker exec -i advdb-postgres psql -U student -d diving_club -c "DELETE FROM payment WHERE participant_id IN (SELECT participant_id FROM dive_participant WHERE trip_id = 10 AND diver_id = 4); DELETE FROM dive_participant WHERE trip_id = 10 AND diver_id = 4;"
```

---

## 7) RLS demonstration

### Goal
Show row-level security filtering on `dive_participant` using `SET LOCAL ROLE` and session GUCs.

### Demo (transactional, rollback) — **READ-ONLY EFFECT (ROLLBACK)**
```powershell
# Transactional demo; ends with ROLLBACK (no persistent data change intended)
@"
BEGIN;
SET LOCAL ROLE club_instructor;
SET LOCAL app.current_instructor_id = '1';
SELECT COUNT(*) AS instructor_1_visible FROM dive_participant;
SELECT COUNT(*) AS instructor_1_other_trips FROM dive_participant WHERE trip_id NOT IN (1, 3, 10);
ROLLBACK;
"@ | docker exec -i advdb-postgres psql -U student -d diving_club
```

**Expected result (if executed on seeded data):** instructor sees only own-trip rows; `instructor_1_other_trips = 0`.

---

## 8) Performance demonstration (Component C)

### Goal
Show before/after logic (indexes/plans) and explain measured results.

### Option A (live, heavy, data-changing load already done in setup) — **READ-ONLY EXPLAIN QUERIES**
Run selected EXPLAIN queries from `05b`/report context (or rerun scripts only with approval). Example:
```powershell
# READ-ONLY query (EXPLAIN ANALYZE executes the SELECT to measure it; no data changes expected)
@"
EXPLAIN (ANALYZE, BUFFERS)
SELECT participant_id, trip_id, diver_id, tags
FROM dive_participant
WHERE tags @> ARRAY['full_rental', 'bapteme'];
"@ | docker exec -i advdb-postgres psql -U student -d diving_club
```

### Option B (static/demo-safe fallback) — **NO DB COMMANDS**
- Show `postgres/05a_perf_volume_and_before.sql` and `postgres/05b_perf_after.sql`.
- Show `docs/performance_report.md` comparison table and raw captured `EXPLAIN (ANALYZE, BUFFERS)` plans (`299.509 -> 50.231 ms` [5.96x], `392.255 -> 10.061 ms` [38.99x], `113.867 -> 8.604 ms` [13.23x]).

---

## 9) Common errors and safe recovery steps

| Issue | Likely cause | Safe recovery |
|---|---|---|
| `docker` command fails / daemon unavailable | Docker Desktop/lab not running | Start/fix lab environment outside this repo; do not attempt destructive repair steps blindly |
| `database "diving_club" does not exist` | DB not recreated | Run section 2.2 then 2.3 (data-changing, intentional) |
| Script fails mid-run | Wrong order / partial state | Check error, fix environment/state, rerun from a clean rebuild (approval required for `down -v`) |
| Concurrency demo does not block | Session 2 started too late / wrong trip state | Use manual 2-terminal method on freshly seeded `trip_id=10`; ensure Terminal 1 has not committed |
| RLS query shows unexpected rows | Wrong role/GUC or superuser bypass context | Re-run in transaction with `SET LOCAL ROLE` and correct `app.current_*`; rollback |
| MV stats look stale after bulk load | MV not refreshed | Run `REFRESH MATERIALIZED VIEW mv_monthly_trip_stats;` (data-changing refresh) |
| Mongo auth error | Wrong env/user/password in lab | Verify lab container credentials; do not hardcode secrets into repo |

**Safe recovery principle:** prefer read-only diagnosis first; use data-changing reset commands only intentionally and with approval when destructive (`docker compose down -v`).
