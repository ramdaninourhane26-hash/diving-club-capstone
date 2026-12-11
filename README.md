# Diving Club Management System
## Polyglot Persistence Capstone — Advanced Databases (UEF11)

**Academic Year:** 2026/2027  
**Institution:** Université Constantine 2  
**Project Type:** Advanced Databases — Final Capstone  
**Team Size:** 2 Members

---

## 1. Project Overview

The Diving Club Management System is a polyglot persistence database application built around CMAS diving club operations: divers, instructors, certifications (`P1` → `P2` → `P3`), training enrollments and tests, dive sites, dive trips, bookings/participants, equipment inventory and loans, payments, and semi-structured post-dive trip reports.

- **PostgreSQL 18 (`advdb-postgres`, database `diving_club`):** Stores the normalized 3NF + object-relational transactional core (12 tables), PL/pgSQL business rules, `SELECT ... FOR UPDATE` booking concurrency safety, views/materialized views, roles, Row-Level Security (RLS), and B-tree/GIN query tuning.
- **MongoDB 8 (`advdb-mongo`, database `diving_club`, collection `trip_reports`):** Stores 10,000 semi-structured trip debriefing documents containing nested sea/weather conditions, participant depth summaries, wildlife sightings arrays, and optional incident logs.

---

## 2. Project Structure

```text
diving-club-capstone/
├── postgres/
│   ├── 01a_schema_A.sql               # Tables 1–6 (diver, instructor, certifications, training)
│   ├── 01b_schema_B.sql               # Composite type gps_point + Tables 7–12 (sites, trips, participants, equipment, loans, payments)
│   ├── 02a_seed_A.sql                 # Seed data for Tables 1–6
│   ├── 02b_seed_B.sql                 # Seed data for Tables 7–12 + sequence sync
│   ├── 03a_logic_A.sql                # check_training_prerequisite(), get_trip_stats(), training trigger
│   ├── 03b_logic_B.sql                # Equipment loan & buddy triggers + book_dive_trip() procedure
│   ├── 04a_views_roles_A.sql          # v_trip_participants, mv_monthly_trip_stats, 4 roles, GRANT/REVOKE
│   ├── 04b_rls_concurrency_B.sql      # RLS policies on dive_participant + RLS check + concurrency test guide
│   ├── 05a_perf_volume_and_before.sql # Bulk scaling (1.1M+ participants & payments) + BEFORE EXPLAIN (ANALYZE, BUFFERS)
│   └── 05b_perf_after.sql             # GIN & composite B-tree indexes + AFTER EXPLAIN (ANALYZE, BUFFERS) + size metrics
├── mongo/
│   ├── 01_seed_trip_reports.js        # Seeds 10,000 trip_reports documents + 3 indexes
│   ├── queries_A.js                   # Q1 (site reports), Q2 (species search), Q3 (sea conditions)
│   └── queries_B.js                   # Q4 (incident logs), Q5 (wildlife aggregation pipeline)
├── docs/
│   ├── ERD.md                         # Mermaid ERD + 12-table summary
│   ├── mongodb_justification.md       # Polyglot architecture, access patterns & PostgreSQL trade-off analysis
│   └── performance_report.md          # Component C Before/After EXPLAIN metrics & index trade-offs
└── README.md
```

---

## 3. Component A — PostgreSQL Object-Relational Core

### 3.1 Schema & Object-Relational Features
- **12 tables in 3NF:** `diver`, `instructor`, `certification_level`, `diver_certification`, `training_enrollment`, `training_test`, `dive_site`, `dive_trip`, `dive_participant`, `equipment`, `equipment_loan`, `payment`. See [docs/ERD.md](docs/ERD.md).
- **Composite Type (`gps_point`):** Models `(latitude, longitude)` on `dive_site.coordinates` with coordinate bounds enforced via `CHECK`.
- **Arrays (`TEXT[]`):** `dive_site.features` and `dive_participant.tags` store multi-valued attributes queried with `@>` and indexed with GIN.
- **Why Table Inheritance Was Intentionally Excluded:** Although `diver` and `instructor` are both people in the club, PostgreSQL table inheritance does not propagate `PRIMARY KEY`, `UNIQUE`, or `FOREIGN KEY` constraints from parent to child tables, which weakens referential integrity across bookings, certifications, and trip leadership. Using normalized 3NF tables with explicit `CHECK` constraints (`client_type IN ('tourist', 'member')`, `instructor_level IN ('M1', 'M2')`) preserves strict PK/FK integrity and cleaner joins.

### 3.2 PL/pgSQL Logic & Concurrency Control
- **Functions:** `check_training_prerequisite(INTEGER, INTEGER)`, `get_trip_stats(INTEGER)`, `trg_check_training_prerequisite()`, `fn_validate_certification_level_prerequisite()`, `fn_validate_diver_certification_prerequisite()`, `fn_validate_equipment_loan()`, `fn_validate_participant_buddy()`, `fn_validate_dive_trip_training_depth()`, `fn_validate_certification_level_max_depth_update()`, `fn_validate_dive_site_max_depth_update()`.
- **Triggers:** `before_training_enrollment_check`, `trg_validate_certification_level_prerequisite`, `trg_validate_diver_certification_prerequisite`, `trg_validate_equipment_loan`, `trg_validate_participant_buddy`, `trg_validate_dive_trip_training_depth`, `trg_validate_certification_level_max_depth_update`, `trg_validate_dive_site_max_depth_update`.
- **Stored Procedure (`book_dive_trip`):** Prevents **Write-Skew / Concurrent Overbooking** (check-then-insert race on available trip capacity) under `READ COMMITTED` by locking the parent `dive_trip` row with `SELECT ... FOR UPDATE`, then inserting into `dive_participant` and `payment` atomically after capacity and eligibility checks.

### 3.3 Views, Roles, and Row-Level Security (RLS)
- **Views:** `v_trip_participants` (`WITH (security_invoker = true)`) and materialized view `mv_monthly_trip_stats`.
- **Roles:** `club_admin`, `club_instructor`, `club_staff`, `club_diver` (least-privilege `GRANT`/`REVOKE`).
- **RLS on `dive_participant` (`ENABLE` + `FORCE`):**
  - `club_admin` and `club_staff`: full access (`pol_admin_all_participants`, `pol_staff_all_participants`).
  - `club_instructor`: `SELECT` and `UPDATE` restricted to trips where `dive_trip.instructor_id = app.current_instructor_id`.
  - `club_diver`: `SELECT` restricted to rows where `diver_id = app.current_diver_id`.

---

## 4. Component B — MongoDB NoSQL Store

- **Collection:** `diving_club.trip_reports` (10,000 documents linked to PostgreSQL IDs `trip_id`, `site_id`, `instructor_id`, `diver_id`).
- **Indexes:** `{ "site.site_id": 1 }`, `{ "wildlife_sightings.species": 1 }`, `{ "sea_conditions.visibility_m": 1, "sea_conditions.water_temperature_c": 1 }`.
- **Queries (`Q1`–`Q5`):** Site lookup sorted by date (`Q1`), species array filter (`Q2`), sea-condition range query (`Q3`), incident report filter (`Q4`), and `$unwind` → `$group` → `$sort` → `$limit` → `$project` wildlife aggregation (`Q5`).
- **Justification:** Trip debriefings combine nested environmental objects, variable-length wildlife arrays, and optional incident logs that are read together in one aggregate boundary. Keeping them in PostgreSQL would require either 5+ joined tables and rigid migrations or large `JSONB` blobs mixed with transactional booking tables. Full details: [docs/mongodb_justification.md](docs/mongodb_justification.md).

---

## 5. Component C — Performance & Tuning Summary

Live-verified on PostgreSQL 18 (`10,000` divers, `20,000` trips, `1,100,015` participants, `1,100,015` payments). Full raw `EXPLAIN (ANALYZE, BUFFERS)` plans and storage trade-offs are stored in [docs/performance_report.md](docs/performance_report.md).

| Query | Before Index | After Index | Speedup |
|---|---|---|---:|
| Q1: `dive_participant.tags @> ARRAY['full_rental', 'bapteme']` | `299.509 ms` (`Parallel Seq Scan`) | `50.231 ms` (`Bitmap Index Scan` on `idx_participant_tags_gin`) | **5.96x** |
| Q2: Open trips in date range + participant count | `392.255 ms` (`Hash Right Join` + `Seq Scan`) | `10.061 ms` (`Bitmap Index Scan` + `Index Only Scan`, `Heap Fetches: 0`) | **38.99x** |
| Q3: Pending payments ordered by `payment_date DESC` | `113.867 ms` (`Parallel Seq Scan` + `Sort`) | `8.604 ms` (`Index Scan` on `idx_payment_status_date`, no Sort) | **13.23x** |

---

## 6. Clean End-to-End Execution (PowerShell / Windows)

All project commands below run from the repository root (`diving-club-capstone/`) against the standard course lab containers `advdb-postgres` and `advdb-mongo`.

### 6.1 Standard Lab Clean Rebuild (Docker Compose)

This project is designed for the **standard course Docker lab** (official Docker Compose configuration provided by the course). This repository does **not** include a Docker Compose file, and the exact Compose file location was not verifiable from this repository alone. Run the Compose commands from the directory containing the official course Docker Compose configuration.

```powershell
# Run in the directory containing the official course Docker Compose configuration
docker compose down -v
docker compose up -d
```

**Warning:** `docker compose down -v` removes Docker volumes and therefore deletes existing PostgreSQL/MongoDB data in that lab environment. Use it only when you intentionally want a clean rebuild.

After the containers are up, return to the repository root (`diving-club-capstone/`) and run the project scripts below.

### 6.2 PostgreSQL Clean Rebuild (Components A + C)

```powershell
# 1. Recreate the diving_club database cleanly
docker exec -i advdb-postgres psql -U student -d advdb -v ON_ERROR_STOP=1 -c "DROP DATABASE IF EXISTS diving_club WITH (FORCE);" -c "CREATE DATABASE diving_club;"

# 2. Execute Components A & C scripts in order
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
- `05a_perf_volume_and_before.sql` and `05b_perf_after.sql` are the Component C bulk-load and performance-measurement scripts (large dataset). Run them after the Component A scripts when you want the full performance study.
- `mv_monthly_trip_stats` is created in `04a_views_roles_A.sql` before the bulk load in `05a`. After running `05a`/`05b`, refresh it before demoing or reporting monthly statistics:

```powershell
docker exec -i advdb-postgres psql -U student -d diving_club -c "REFRESH MATERIALIZED VIEW mv_monthly_trip_stats;"
```

### 6.3 Concurrency Test (`book_dive_trip` `SELECT ... FOR UPDATE`)

Run on a freshly seeded database (after `04b_rls_concurrency_B.sql`). Trip `10` has `capacity = 2` with `1` confirmed participant (`1` spot remaining). Open **two** PowerShell terminals:

```powershell
# Terminal 1
docker exec -it advdb-postgres psql -U student -d diving_club
# Inside psql:
# BEGIN;
# CALL book_dive_trip(10, 4, 'tourist', 4500.00, 'cash');
# (Do not commit yet)
```

```powershell
# Terminal 2 (while Terminal 1 holds the transaction open)
docker exec -it advdb-postgres psql -U student -d diving_club
# Inside psql:
# BEGIN;
# CALL book_dive_trip(10, 6, 'tourist', 4500.00, 'card');
# -> Blocks on dive_trip(10) FOR UPDATE lock.
# Once Terminal 1 runs COMMIT;, Terminal 2 immediately fails with:
# ERROR: Trip ID 10 is full (2 / 2 spots taken).
# ROLLBACK;
```

### 6.4 MongoDB Seed & Queries (Component B)

```powershell
Get-Content .\mongo\01_seed_trip_reports.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet diving_club'
Get-Content .\mongo\queries_A.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet diving_club'
Get-Content .\mongo\queries_B.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin --quiet diving_club'
```

---

**Course:** Advanced Databases (UEF11) — Polyglot Persistence Capstone  
**Institution:** Université Constantine 2 | **Academic Year:** 2026/2027
