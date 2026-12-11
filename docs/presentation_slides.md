# Diving Club Management System — Oral Defense Slide Deck (13 Slides)

---

## Slide 1: Title & Team
**Visual:** Clean title banner with diving club theme + architecture badge (`PostgreSQL 18` + `MongoDB 8`).
- **Title:** CMAS Diving Club Management System — Polyglot Persistence Capstone
- **Course:** Advanced Databases (UEF11) — Université Constantine 2 (2026/2027)
- **Team:** Member A & Member B (shared ownership across Components A, B, and C)

**Speaker Notes:**
Introduce the domain—a CMAS-based diving club managing certifications, trips, equipment, payments, and post-dive debriefings—and state upfront that we split implementation cleanly while both mastering all components.

---

## Slide 2: Domain & Problem Statement (CMAS Diving Club)
**Visual:** Process flow diagram: `Diver/Cert` → `Enrollment/Test` → `Trip Booking + Equipment Loan + Payment` → `Post-Dive Report`.
- **Two client profiles:** Tourists (exploration dives `<= 12m`) vs. Club Members (CMAS training `P1 -> P2 -> P3`, `20m/30m/40m`).
- **Safety & business rules:**
  - Strict prerequisite chain (`P1` before `P2`, `P2` before `P3`).
  - Equipment inspections (`next_inspection_date > last_inspection_date`), single active loan per item.
  - Zero overbooking on limited boat/instructor capacity.
- **Data diversity:** Transactional ACID bookings vs. flexible, nested sea/wildlife debriefings.

**Speaker Notes:**
Highlight why a single database model is awkward here: booking capacity and payments need strict ACID transactions, while post-dive wildlife and incident reports vary wildly from trip to trip.

---

## Slide 3: Polyglot Architecture (PostgreSQL vs. MongoDB)
**Visual:** Two-column split diagram showing PostgreSQL 18 (`diving_club`, 12 tables) on the left, MongoDB 8 (`diving_club.trip_reports`, 10,000 docs) on the right, linked by `trip_id`, `site_id`, `instructor_id`, `diver_id`.
- **PostgreSQL 18 (Transactional Core):** 12 normalized tables, PL/pgSQL triggers & procedures, `SELECT ... FOR UPDATE`, roles & RLS, B-tree/GIN tuning.
- **MongoDB 8 (Document Store):** `trip_reports` collection (10,000 docs) for nested sea conditions, wildlife arrays, and optional incident logs.
- **Integration:** MongoDB embeds read-optimized snapshots and references PostgreSQL IDs.

**Speaker Notes:**
Emphasize that MongoDB complements rather than replaces PostgreSQL—each engine handles the workload it is built for.

---

## Slide 4: Relational Core & Object-Relational Choices
**Visual:** Simplified ER diagram of the 12 tables + callout boxes for `gps_point`, `TEXT[]`, and "No Table Inheritance".
- **12 tables in 3NF:** `diver`, `instructor`, `certification_level`, `diver_certification`, `training_enrollment`, `training_test`, `dive_site`, `dive_trip`, `dive_participant`, `equipment`, `equipment_loan`, `payment`.
- **Object-Relational Features:**
  - Composite type `gps_point(latitude, longitude)` with `chk_gps_bounds`.
  - Arrays `dive_site.features TEXT[]` and `dive_participant.tags TEXT[]`.
- **Why Table Inheritance Was Excluded:** PostgreSQL `INHERITS` does not propagate `PRIMARY KEY`, `UNIQUE`, or `FOREIGN KEY` constraints to child tables; 3NF + `CHECK` constraints (`client_type`, `instructor_level`) guarantees strict referential integrity.

**Speaker Notes:**
Be ready for the classic oral question on inheritance—explicitly mention constraint non-propagation as the decisive engineering reason.

---

## Slide 5: Business Logic in PL/pgSQL
**Visual:** Code-flow cards for triggers + `book_dive_trip()`.
- **Functions:** `check_training_prerequisite(diver_id, level_id)` and `get_trip_stats(trip_id)`.
- **8 Triggers (`BEFORE INSERT OR UPDATE` / `BEFORE UPDATE`):**
  - `before_training_enrollment_check`: enforces valid, non-expired CMAS prerequisites.
  - `trg_validate_certification_level_prerequisite`: enforces exact `P1` / `P2->P1` / `P3->P2` progression.
  - `trg_validate_diver_certification_prerequisite`: blocks `P2`/`P3` awards without valid prerequisite and blocks invalidating an active prerequisite.
  - `trg_validate_dive_trip_training_depth`, `trg_validate_certification_level_max_depth_update` & `trg_validate_dive_site_max_depth_update`: enforce `planned_max_depth <= site_max_depth` and `<= configured_max_depth`.
  - `trg_validate_equipment_loan`: locks equipment (`FOR UPDATE`), checks `'good'` condition, valid inspection, and no active overlap (plus partial unique index `uq_equipment_active_loan`).
  - `trg_validate_participant_buddy`: ensures buddy is booked (`confirmed`/`attended`) on the same trip.
- **Procedure (`book_dive_trip`):** Atomic booking + 1:1 `'pending'` payment creation.

**Speaker Notes:**
Explain that rules live inside the database layer so no application client can bypass safety or financial invariants.

---

## Slide 6: Concurrency Safety (`SELECT ... FOR UPDATE`)
**Visual:** Two-timeline sequence diagram (`Session 1` vs `Session 2` on `trip_id = 10`, `capacity = 2`).
- **Anomaly Prevented:** **Write-Skew / Concurrent Overbooking** (check-then-insert race on available trip capacity) under `READ COMMITTED`, prevented by `SELECT ... FOR UPDATE` on the `dive_trip` parent row.
- **Mechanism:** `book_dive_trip` locks the parent `dive_trip` row with `SELECT ... FOR UPDATE`.
- **Live 2-Session Proof (`trip_id = 10`, 1 of 2 spots taken):**
  1. Session 1 runs `CALL book_dive_trip(10, 4, ...)` → succeeds (`spots remaining = 0`), holds lock.
  2. Session 2 runs `CALL book_dive_trip(10, 6, ...)` → **blocks** until Session 1 commits.
  3. Session 1 commits → Session 2 immediately fails: `ERROR: Trip ID 10 is full (2 / 2 spots taken).`

**Speaker Notes:**
Point out why `UNIQUE(trip_id, diver_id)` alone cannot stop two *different* divers from taking the last seat—locking the parent `dive_trip` row serializes bookings per trip without locking the whole table.

---

## Slide 7: Security Model — Views, Roles & RLS
**Visual:** Matrix showing the 4 roles (`club_admin`, `club_instructor`, `club_staff`, `club_diver`) vs. `dive_participant` RLS behavior.
- **Views:** `v_trip_participants` (`WITH (security_invoker = true)`) + `mv_monthly_trip_stats` (materialized view, `24` monthly rows).
- **Least-Privilege Roles (`NOLOGIN`):** `club_admin`, `club_instructor`, `club_staff`, `club_diver`; default `PUBLIC` revoked.
- **RLS (`ENABLE` + `FORCE ROW LEVEL SECURITY` on `dive_participant`):**
  - Admin & Staff: full access (`pol_admin_all_participants`, `pol_staff_all_participants`).
  - Instructor: `SELECT`/`UPDATE` only on own trips (`app.current_instructor_id`).
  - Diver: `SELECT` only own rows (`app.current_diver_id`).

**Speaker Notes:**
Highlight `WITH (security_invoker = true)` on `v_trip_participants`—without it, views run as the owner and would bypass RLS!

---

## Slide 8: Why MongoDB? (`trip_reports` & Access Patterns)
**Visual:** JSON document snippet of a `trip_reports` document highlighting embedded objects & arrays.
- **Collection:** `diving_club.trip_reports` (`10,000` documents, 3 custom indexes + `_id_`).
- **4 Core Access Patterns:** Full report read by site, species array search, nested sea-condition range filtering, and species/site aggregation.
- **Why MongoDB Fits:** Aggregate boundary per trip, variable-length arrays (`wildlife_sightings`, `incident_logs`), evolving sensor/observation fields.
- **What PostgreSQL Would Lose:** 5+ normalized join tables + frequent schema migrations. PostgreSQL `JSONB` supports nested data, querying, indexing, and aggregation, but MongoDB is selected here for a more natural fit with this project's embedded-array debrief access patterns (`$unwind`/`$group` pipelines and multikey array indexing) while avoiding JSONB heap/WAL bloat in the transactional core.

**Speaker Notes:**
Compare both relational EAV/multi-table decomposition and `JSONB` against MongoDB's document model cleanly.

---

## Slide 9: MongoDB Queries & Wildlife Aggregation (`Q1`–`Q5`)
**Visual:** Summary table of `Q1`–`Q5` + bar chart/sample output of `Q5` top species.
- **Q1 (`site.site_id: 1`):** Latest 5 reports for *Baie de Collo*, sorted by `trip_date: -1`.
- **Q2 (`wildlife_sightings.species`):** Multikey index lookup for *Caretta caretta (Sea Turtle)*.
- **Q3 (`visibility_m >= 15`, `water_temperature_c` 20–27):** Compound index range filter.
- **Q4 (`incident_logs.0 $exists: true`):** Found **1,250** reports with logged incidents.
- **Q5 (Aggregation Pipeline):** `$unwind` → `$group` → `$sort` → `$limit` → `$project` (top pair: *Crique de Tipaza* / *Diplodus sargus (White Seabream)*, `668` sightings, `3,340` individuals, `8m` avg depth).

**Speaker Notes:**
Note how Q1–Q3 exercise the 3 custom indexes directly, while Q5 demonstrates multi-stage array unwinding and grouping.

---

## Slide 10: Component C — Scaling to 1.1M Rows & Baseline
**Visual:** Volume bar chart (`10k` divers, `20k` trips, `1.1M` participants, `1.1M` payments) + Seq Scan flame/cost callout.
- **Realistic Scale (`05a_perf_volume_and_before.sql`):** `10,000` divers, `20,000` trips, **`1,100,015`** `dive_participant` rows, **`1,100,015`** `payment` rows (`VACUUM ANALYZE` + `CHECKPOINT`).
- **Baseline (Un-indexed) Plans:**
  - **Q1 (`tags @> ...`):** `Parallel Seq Scan` → **299.509 ms** (`16,953` buffers).
  - **Q2 (Open trips + count):** `Hash Right Join` + `Seq Scan` on both tables → **392.255 ms** (`16,892` buffers).
  - **Q3 (Pending payments sorted):** `Parallel Seq Scan` + `Sort` → **113.867 ms** (`9,318` buffers).

**Speaker Notes:**
Explain why we scaled beyond 100k to 1.1M rows: on modern SSD/RAM, smaller tables finish too fast in cache; 1.1M rows makes full table scans clearly visible (> 110–390 ms).

---

## Slide 11: Indexing Strategy & Before/After Speedup
**Visual:** Side-by-side Before/After latency chart (`299.5 -> 50.2 ms`, `392.3 -> 10.1 ms`, `113.9 -> 8.6 ms`).

| Query | Index Added | Before | After | Speedup |
|---|---|---:|---:|---:|
| **Q1: Tag containment (`@>`)** | `idx_participant_tags_gin` (`GIN`) | 299.509 ms | 50.231 ms | **5.96x** |
| **Q2: Open trips + counts** | `idx_dive_trip_status_date` + `idx_participant_trip_status` (`B-tree`) | 392.255 ms | 10.061 ms | **38.99x** |
| **Q3: Pending payments `DESC`** | `idx_payment_status_date` (`B-tree`) | 113.867 ms | 8.604 ms | **13.23x** |

- **Key Planner Wins:** Q2 switched from `Hash Right Join` + dual `Seq Scan` to `Bitmap Index Scan` + **`Index Only Scan` (`Heap Fetches: 0`)**; Q3 eliminated the `Sort` node completely.

**Speaker Notes:**
Point out `Index Only Scan` in Q2—made possible because the composite index `(trip_id, booking_status)` covers the query and `VACUUM ANALYZE` updated the Visibility Map.

---

## Slide 12: Index Trade-Offs (Storage & Write Cost)
**Visual:** Stacked bar of Heap vs. Index sizes (`dive_participant`: 130 MB heap / 62 MB indexes; `payment`: 72 MB heap / 55 MB indexes).
- **Storage Overhead:**
  - `dive_participant`: `130 MB` heap + `62 MB` indexes (`47.7%` overhead; `idx_participant_trip_status` = `8,056 kB`, `idx_participant_tags_gin` = `2,528 kB`).
  - `payment`: `72 MB` heap + `55 MB` indexes (`76.4%` overhead; `idx_payment_status_date` = `8,160 kB`).
- **Write Amplification:** Every `INSERT` updates all indexes (`4` on `dive_participant`); updates to indexed columns block HOT updates.
- **GIN Maintenance Cost:** Indexes each array element into posting lists; `fastupdate` buffers writes until flushed. Justified only for selective read-heavy `@>` filters.

**Speaker Notes:**
Conclude that indexing is always an engineering trade-off between read latency, disk footprint, and write throughput.

---

## Slide 13: Live Demo Roadmap & Key Takeaways
**Visual:** 5-step checklist icon bar + "Questions?" footer.
- **Live Demo Plan (< 5 min):**
  1. Schema, Views & Materialized View (`\dt`, `\dv`, `\dm`, `REFRESH MATERIALIZED VIEW`).
  2. Trigger rejection (`training_enrollment` without prerequisite) + 2-session `book_dive_trip` concurrency lock.
  3. RLS proof (`club_instructor` vs `club_staff` on `dive_participant`).
  4. MongoDB `Q4` & `Q5` aggregation on `10,000` reports.
  5. `EXPLAIN (ANALYZE, BUFFERS)` verification on 1.1M rows.
- **Key Takeaway:** Polyglot persistence + database-enforced invariants + empirical tuning deliver both strict safety and high analytical speed.

**Speaker Notes:**
Transition smoothly into the live demo terminal.
