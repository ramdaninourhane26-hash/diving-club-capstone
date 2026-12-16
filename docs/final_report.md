# Diving Club Management System — Final Capstone Report

**Course:** Advanced Databases (UEF11) — Polyglot Persistence Capstone  
**Institution:** Université Constantine 2  
**Academic Year:** 2026/2027  
**Team Size:** 2 Members (Member A & Member B)  
**Target Engines:** PostgreSQL 18 (`advdb-postgres`) & MongoDB 8 (`advdb-mongo`)

---

## 1. Title Page & Team Contributions

### 1.1 Project Identification
- **Title:** CMAS-Based Diving Club Management System (Polyglot Persistence Architecture)
- **Repository:** `diving-club-capstone`
- **Databases:**
  - `diving_club` on **PostgreSQL 18** (Object-Relational Core, PL/pgSQL Logic, Concurrency, Security, and Performance Tuning)
  - `diving_club` (`trip_reports` collection) on **MongoDB 8** (Semi-Structured Trip Debriefing Store)

### 1.2 Team Contributions
Both team members collaborated on the domain model, cross-database integration, and end-to-end verification against `advdb-postgres` (verification database `diving_club_verify`) and `advdb-mongo`. Both are prepared to explain and defend every component of the system during the oral defense.

*Allocation reference:* `Diving_Club_Management_System_15_Day_Plan_FINAL.xlsx` ("15-Day Plan"). The table below maps the planned responsibilities to the actual repository artifacts (file names and some implementation details evolved from the original plan).

| Area (actual artifacts) | Member 1 — Nourhane (planned lead / contribution) | Member 2 (planned lead / contribution) | Joint |
|---|---|---|---|
| **Domain scope & ERD** | Drafted domain description, entities, and first ER diagram (Day 1). | Reviewed ERD and identified trips, participants, equipment, loans, and related entities (Day 1). | Agreed scope, relationships, and final ERD/cardinality decisions (Day 1). Final ERD artifact: `docs/ERD.md` (Member 1 draft, Member 2 review, joint final decisions). |
| **Schema & constraints (Component A)** | Created/reviewed diver-side core tables and constraints: `diver`, `instructor`, `certification_level`, `diver_certification`, `training_enrollment`, `training_test` (`postgres/01a_schema_A.sql`, `postgres/02a_seed_A.sql`). | Created/reviewed trip/equipment-side tables and constraints: `dive_site`, `dive_trip`, `dive_participant`, `equipment`, `equipment_loan`, `payment` (`postgres/01b_schema_B.sql`, `postgres/02b_seed_B.sql`). | Integrated 12-table PostgreSQL schema and validated constraints together (planned Day 7 integration). |
| **Object-relational features** | `gps_point` composite type and `dive_site.coordinates` usage (`postgres/01b_schema_B.sql`) in the final schema. | `TEXT[]` features/tags and documented inheritance-exclusion rationale (`docs/final_report.md`, schema comments). | Final feature placement reviewed jointly in the integrated schema. |
| **PL/pgSQL, transaction safety, concurrency** | Eligibility/progression/prerequisite logic & stats: `check_training_prerequisite()`, `trg_check_training_prerequisite()`, `fn_validate_certification_level_prerequisite()`, `fn_validate_diver_certification_prerequisite()`, `get_trip_stats()` (`postgres/03a_logic_A.sql`). | Equipment/buddy/depth validation and safe booking: `fn_validate_equipment_loan()`, `fn_validate_participant_buddy()`, `fn_validate_dive_trip_training_depth()`, `fn_validate_certification_level_max_depth_update()`, `fn_validate_dive_site_max_depth_update()`, `book_dive_trip()` with row locking (`postgres/03b_logic_B.sql`), plus 2-session concurrency scenario (`postgres/04b_rls_concurrency_B.sql`). | Integrated and tested PL/pgSQL, certification progression, site/level depth constraints, and booking concurrency behavior together. |
| **Views, security & RLS** | Upcoming/participant reporting view and materialized stats view: `v_trip_participants`, `mv_monthly_trip_stats` (`postgres/04a_views_roles_A.sql`). | Roles/GRANT/REVOKE/RLS implementation and policies (`postgres/04a_views_roles_A.sql`, `postgres/04b_rls_concurrency_B.sql`). | Validated PostgreSQL security/RLS behavior together (planned Day 7). |
| **MongoDB (Component B)** | Designed diver/report mapping and wrote queries Q1–Q2 (`mongo/queries_A.js`); generated/implemented consistent MongoDB seed documents using PostgreSQL identifiers (`mongo/01_seed_trip_reports.js`). | Designed embedded debrief structure and wrote queries Q3–Q5 including aggregation (`mongo/queries_A.js` Q3, `mongo/queries_B.js` Q4–Q5); wrote MongoDB engine-choice justification (`docs/mongodb_justification.md`). | Implemented and tested the 5 MongoDB queries together (planned Day 9). |
| **Performance (Component C)** | Participant-volume generation and participant/date lookup measurement focus (`postgres/05a_perf_volume_and_before.sql`), plus B-tree tuning contribution (`postgres/05b_perf_after.sql`). | Aggregation/feature-search measurement focus (`postgres/05a_perf_volume_and_before.sql`) and GIN index on array/feature workload (`postgres/05b_perf_after.sql`, `idx_dive_site_features_gin`). | Joint benchmark design/review and before/after interpretation (`docs/performance_report.md`). |
| **Documentation, demo & defense** | Wrote domain/ERD/PostgreSQL schema-object-relational/views-security/performance findings sections and prepared corresponding demo explanation. | Wrote PL/pgSQL/transaction-safety/MongoDB/performance findings sections and prepared README/rebuild instructions (`README.md`). | Completed/reviewed report together (Day 14) and rehearsed full-project defense together (Day 15); both members can defend all parts. |

---

## 2. Domain Description & Business Requirements

The system models the operations of a **CMAS-affiliated diving club** that serves both occasional tourists and registered club members:

1. **Divers & Club Membership:** Every diver is classified as `'tourist'` (no `membership_date`) or `'member'` (mandatory `membership_date`), enforced by `chk_diver_membership_date`, with status in `('active', 'inactive', 'suspended')`.
2. **Instructors & CMAS Hierarchy:** Instructors hold CMAS monitor qualifications `'M1'` or `'M2'` with unique `qualification_ref` identifiers. Diving certifications follow the strict progression:
   - **P1** (`configured_max_depth = 20m`, no prerequisite)
   - **P2** (`configured_max_depth = 30m`, prerequisite: valid `P1`)
   - **P3** (`configured_max_depth = 40m`, prerequisite: valid `P2`)
3. **Training Enrollments & Evaluations:** Divers can only enroll in a `P2` or `P3` course if they hold a non-expired, non-revoked prerequisite certificate (`valid` and `expiration_date IS NULL OR expiration_date >= CURRENT_DATE`). Practical/theory evaluations are stored in `training_test` with `score` in `[0, 100]` and `result` in `('passed', 'failed')`.
4. **Dive Sites & Dive Trips:** Sites store geographic coordinates (`gps_point`) and multi-valued tags (`features TEXT[]`). All trips must satisfy `planned_max_depth <= dive_site.site_max_depth` (enforced on `dive_trip` by `trg_validate_dive_trip_training_depth` and protected against site depth reductions by `trg_validate_dive_site_max_depth_update`). Trips are strictly partitioned by `chk_trip_type_rules`:
   - **Exploration trips (`'exploration'`):** `target_level_id IS NULL` and `planned_max_depth <= 12` meters.
   - **Training trips (`'training'`):** `target_level_id IS NOT NULL` and `planned_max_depth <= certification_level.configured_max_depth` (enforced by `trg_validate_dive_trip_training_depth`, protected by `trg_validate_certification_level_max_depth_update`, and bounded overall by `planned_max_depth <= 40` meters).
5. **Bookings, Buddy Rules & Capacity:** A diver can book at most once per trip (`uq_trip_diver`). A diver cannot be their own buddy (`chk_not_own_buddy`), and any assigned `buddy_diver_id` must already hold an active (`'confirmed'` or `'attended'`) booking on the same trip. Total `'confirmed'`/`'attended'` bookings must never exceed `dive_trip.capacity`.
6. **Equipment & Loans:** Club gear (`'cylinder'`, `'regulator'`, `'bcd'`, `'wetsuit'`, `'computer'`) tracks condition (`'good'`, `'maintenance'`, `'retired'`) and inspection windows (`next_inspection_date > last_inspection_date`). Only `'good'`, in-inspection equipment with no other `'active'` loan can be loaned out.
7. **Payments:** Each booking has a 1:0..1 `payment` record (`UNIQUE (participant_id)`) with positive `amount`, `payment_method` in `('cash', 'card', 'transfer')`, and `payment_status` in `('pending', 'paid', 'refunded')`.
8. **Post-Dive Trip Reports (MongoDB):** After each outing, instructors submit semi-structured debriefing reports containing sea conditions, weather observations, participant depths, variable wildlife sightings, and optional incident logs.

---

## 3. Component A — PostgreSQL Object-Relational Core

### 3.1 Normalized 3NF Schema (12 Tables)

The relational core consists of exactly **12 tables in Third Normal Form (3NF)** defined in `postgres/01a_schema_A.sql` and `postgres/01b_schema_B.sql`.

```mermaid
erDiagram
    diver {
        int diver_id PK
        varchar full_name
        varchar email UK
        varchar phone
        date birth_date
        varchar client_type
        date membership_date
        varchar status
    }
    instructor {
        int instructor_id PK
        varchar full_name
        varchar email UK
        varchar instructor_level
        date qualification_date
        varchar qualification_ref UK
        varchar status
    }
    certification_level {
        int level_id PK
        varchar code UK
        varchar organization
        int configured_max_depth
        int prerequisite_level_id FK
    }
    diver_certification {
        int diver_cert_id PK
        int diver_id FK
        int level_id FK
        date date_obtained
        date expiration_date
        varchar status
        varchar certificate_ref UK
    }
    training_enrollment {
        int enrollment_id PK
        int diver_id FK
        int target_level_id FK
        int instructor_id FK
        date start_date
        date end_date
        varchar status
    }
    training_test {
        int test_id PK
        int enrollment_id FK
        int instructor_id FK
        date test_date
        numeric score
        varchar result
    }
    dive_site {
        int site_id PK
        varchar name UK
        gps_point coordinates
        int site_max_depth
        varchar difficulty
        text_array features
    }
    dive_trip {
        int trip_id PK
        int site_id FK
        int instructor_id FK
        timestamp trip_date
        varchar trip_type
        int target_level_id FK
        int planned_max_depth
        int capacity
        varchar status
    }
    dive_participant {
        int participant_id PK
        int trip_id FK
        int diver_id FK
        varchar booking_status
        timestamp booked_at
        varchar role
        int buddy_diver_id FK
        text_array tags
    }
    equipment {
        int equipment_id PK
        varchar serial_number UK
        varchar equipment_type
        varchar condition
        date last_inspection_date
        date next_inspection_date
    }
    equipment_loan {
        int loan_id PK
        int equipment_id FK
        int participant_id FK
        timestamp loan_date
        timestamp return_date
        varchar status
    }
    payment {
        int payment_id PK
        int participant_id FK
        numeric amount
        timestamp payment_date
        varchar payment_method
        varchar payment_status
    }

    certification_level |o--o{ certification_level : "prerequisite"
    diver ||--o{ diver_certification : "holds"
    certification_level ||--o{ diver_certification : "grants"
    diver ||--o{ training_enrollment : "enrolls"
    certification_level ||--o{ training_enrollment : "targets"
    instructor ||--o{ training_enrollment : "supervises"
    training_enrollment ||--o{ training_test : "evaluated_by"
    instructor ||--o{ training_test : "grades"
    dive_site ||--o{ dive_trip : "hosts"
    instructor ||--o{ dive_trip : "leads"
    certification_level |o--o{ dive_trip : "target_level"
    dive_trip ||--o{ dive_participant : "has"
    diver ||--o{ dive_participant : "books"
    diver |o--o{ dive_participant : "buddy_for"
    equipment ||--o{ equipment_loan : "loaned_as"
    dive_participant ||--o{ equipment_loan : "borrows"
    dive_participant ||--o| payment : "paid_via"
```

| # | Table | Primary Key | Key Foreign Keys & Integrity Constraints |
|---|---|---|---|
| 1 | `diver` | `diver_id` | `UNIQUE(email)`, `CHECK(client_type IN ('tourist','member'))`, `chk_diver_membership_date` |
| 2 | `instructor` | `instructor_id` | `UNIQUE(email)`, `UNIQUE(qualification_ref)`, `CHECK(instructor_level IN ('M1','M2'))` |
| 3 | `certification_level` | `level_id` | `UNIQUE(code)`, self-FK `prerequisite_level_id`, `chk_level_prerequisite`, `CHECK(configured_max_depth IN (20,30,40))` |
| 4 | `diver_certification` | `diver_cert_id` | FKs `diver_id`, `level_id`; `UNIQUE(certificate_ref)`, `uq_diver_level_date`, `chk_certification_dates` |
| 5 | `training_enrollment` | `enrollment_id` | FKs `diver_id`, `target_level_id`, `instructor_id`; `chk_enrollment_dates` |
| 6 | `training_test` | `test_id` | FKs `enrollment_id`, `instructor_id`; `CHECK(score BETWEEN 0 AND 100)`, `CHECK(result IN ('passed','failed'))` |
| 7 | `dive_site` | `site_id` (identity) | `UNIQUE(name)`, `coordinates gps_point`, `features TEXT[]`, `chk_gps_bounds`, `CHECK(site_max_depth BETWEEN 1 AND 60)` |
| 8 | `dive_trip` | `trip_id` (identity) | FKs `site_id`, `instructor_id`, `target_level_id`; `chk_trip_type_rules`, `CHECK(planned_max_depth > 0 AND planned_max_depth <= 40)` |
| 9 | `dive_participant` | `participant_id` (identity) | FKs `trip_id`, `diver_id`, `buddy_diver_id`; `uq_trip_diver`, `chk_not_own_buddy`, `tags TEXT[]` |
| 10 | `equipment` | `equipment_id` (identity) | `UNIQUE(serial_number)`, `chk_inspection_dates` |
| 11 | `equipment_loan` | `loan_id` (identity) | FKs `equipment_id`, `participant_id`; `chk_loan_dates`, partial unique `uq_equipment_active_loan` (`03b_logic_B.sql`) |
| 12 | `payment` | `payment_id` (identity) | FK `UNIQUE(participant_id)`, `CHECK(amount > 0)`, `CHECK(payment_method/payment_status)` |

### 3.2 Object-Relational Design Choices & Exclusion of Table Inheritance

1. **Composite Type (`gps_point`):**
   ```sql
   CREATE TYPE gps_point AS (
       latitude  NUMERIC(9,6),
       longitude NUMERIC(9,6)
   );
   ```
   Used on `dive_site.coordinates` together with `chk_gps_bounds` (`(coordinates).latitude BETWEEN -90 AND 90 AND (coordinates).longitude BETWEEN -180 AND 180`), keeping latitude and longitude as a cohesive domain value without extra joins.
2. **Array Columns (`TEXT[]`):**
   - `dive_site.features TEXT[]`: stores site attributes such as `ARRAY['reef', 'calm_water', 'sandy_bottom']`.
   - `dive_participant.tags TEXT[]`: stores booking tags such as `ARRAY['full_rental', 'bapteme']`.
   Both support native `@>` containment queries accelerated by GIN indexes (`idx_dive_site_features_gin`, `idx_participant_tags_gin`).
3. **Why PostgreSQL Table Inheritance Was Intentionally Excluded:**
   Although `diver` and `instructor` share person-like attributes (`full_name`, `email`), PostgreSQL table inheritance (`INHERITS`) **does not automatically propagate `PRIMARY KEY`, `UNIQUE`, or `FOREIGN KEY` constraints** to child tables, nor does a foreign key to a parent table automatically match rows in child tables. Using inheritance would compromise referential integrity across `diver_certification`, `training_enrollment`, `dive_trip`, and `dive_participant`. Instead, separate normalized tables with explicit `CHECK` constraints (`client_type`, `instructor_level`) provide strict PK/FK enforcement, clean indexes, and predictable query planning.

### 3.3 PL/pgSQL Business Logic

Defined in `postgres/03a_logic_A.sql` and `postgres/03b_logic_B.sql`:

| Routine | Kind | Responsibility |
|---|---|---|
| `check_training_prerequisite(p_diver_id, p_target_level_id)` | Function (`BOOLEAN`) | Resolves `prerequisite_level_id`; returns `TRUE` for `P1` or checks `diver_certification` for a `valid`, non-expired prerequisite certificate. |
| `get_trip_stats(p_trip_id)` | SQL Function (`TABLE`) | Returns `(trip_id, participant_count)` counting distinct divers registered on `p_trip_id`. |
| `trg_check_training_prerequisite()` / `before_training_enrollment_check` | Trigger Function + `BEFORE INSERT OR UPDATE` Trigger | Blocks any `training_enrollment` row whose diver lacks the required CMAS prerequisite. |
| `fn_validate_certification_level_prerequisite()` / `trg_validate_certification_level_prerequisite` | Trigger Function + `BEFORE INSERT OR UPDATE` Trigger | Enforces exact certification progression mapping: `P1` has no prerequisite, `P2` requires `P1`, `P3` requires `P2`; rejects self-reference/invalid mappings. |
| `fn_validate_diver_certification_prerequisite()` / `trg_validate_diver_certification_prerequisite` | Trigger Function + `BEFORE INSERT OR UPDATE` Trigger | Rejects awarding `P2`/`P3` when the same diver lacks a valid (non-expired, non-revoked) prerequisite certification; also prevents invalidating a prerequisite while a dependent higher-level valid cert remains. |
| `fn_validate_dive_trip_training_depth()` / `trg_validate_dive_trip_training_depth` | Trigger Function + `BEFORE INSERT OR UPDATE` Trigger | Enforces depth limits at DB level: all trips must satisfy `planned_max_depth <= dive_site.site_max_depth`, and training trips must satisfy `planned_max_depth <= certification_level.configured_max_depth`. |
| `fn_validate_certification_level_max_depth_update()` / `trg_validate_certification_level_max_depth_update` | Trigger Function + `BEFORE UPDATE OF configured_max_depth` Trigger | Prevents lowering a certification level max depth below existing training trips that reference that level. |
| `fn_validate_dive_site_max_depth_update()` / `trg_validate_dive_site_max_depth_update` | Trigger Function + `BEFORE UPDATE OF site_max_depth` Trigger | Prevents lowering a dive site's `site_max_depth` below existing trips planned at that site. |
| `fn_validate_equipment_loan()` / `trg_validate_equipment_loan` | Trigger Function + `BEFORE INSERT OR UPDATE` Trigger | Locks the `equipment` row (`FOR UPDATE`), verifies `condition = 'good'` and `next_inspection_date >= CURRENT_DATE`, and ensures no concurrent active loan exists (backed by partial unique index `uq_equipment_active_loan`). |
| `fn_validate_participant_buddy()` / `trg_validate_participant_buddy` | Trigger Function + `BEFORE INSERT OR UPDATE` Trigger | Verifies that a non-null `buddy_diver_id` holds a `'confirmed'` or `'attended'` booking on the same `trip_id`. |
| `book_dive_trip(...)` | Stored Procedure | Executes an atomic, concurrency-safe trip booking + initial `'pending'` payment creation. |

### 3.4 Transaction Safety & Concurrency Control

#### Named Anomaly: Write-Skew / Concurrent Overbooking
Under PostgreSQL's default `READ COMMITTED` isolation level, if two concurrent booking transactions check `COUNT(*) FROM dive_participant WHERE trip_id = 10` without locking the parent `dive_trip` row, both transactions observe the same available capacity (`1` confirmed participant out of `capacity = 2`), both conclude 1 spot remains, and both attempt to insert a new participant—resulting in **3 confirmed participants on a 2-seat trip** (overbooking). This check-then-insert race across two concurrent bookings is prevented by `SELECT ... FOR UPDATE` on the parent `dive_trip` row, which serializes competing booking transactions for the same trip.

#### Mechanism: Pessimistic Row-Level Locking (`SELECT ... FOR UPDATE`)
Inside `book_dive_trip` (`postgres/03b_logic_B.sql`):
1. **Step 1:** Executes `SELECT ... INTO v_trip FROM dive_trip WHERE trip_id = p_trip_id FOR UPDATE;` to acquire an exclusive row lock on the target trip. Any concurrent transaction attempting to book the same `trip_id` blocks immediately on this lock until the first transaction commits or rolls back.
2. **Step 2:** Validates that the trip is `'open'` and the diver is `'active'`.
3. **Step 3:** Counts `'confirmed'` and `'attended'` rows under the lock and raises an exception if `v_current_count >= v_trip.capacity`.
4. **Step 4:** For `'training'` trips, validates `planned_max_depth <= configured_max_depth` and calls `check_training_prerequisite(p_diver_id, v_trip.target_level_id)`.
5. **Step 5 & 6:** Inserts the `dive_participant` row (`'confirmed'`) and its 1:1 `'pending'` `payment` row atomically.

#### Verified 2-Session Execution Proof
Verified live against `advdb-postgres` (`diving_club_verify`) on `trip_id = 10` (`capacity = 2`, 1 seeded participant):
- **Session 1:** `BEGIN; CALL book_dive_trip(10, 4, 'tourist', 4500.00, 'cash');` -> succeeded (`NOTICE: Booking confirmed: participant_id = 17, trip_id = 10, spots remaining = 0.`), held lock for 2 seconds, then `COMMIT;`.
- **Session 2:** `BEGIN; CALL book_dive_trip(10, 6, 'tourist', 4500.00, 'card');` -> blocked on `FOR UPDATE`, unblocked upon Session 1's commit, and failed with `ERROR: Trip ID 10 is full (2 / 2 spots taken).`.
- **Post-check:** `confirmed_count = 2` (never 3).

### 3.5 Views, Materialized View, and Security Model

Defined in `postgres/04a_views_roles_A.sql` and `postgres/04b_rls_concurrency_B.sql`:

1. **Views:**
   - **Standard View:** `v_trip_participants` created `WITH (security_invoker = true)`, joining `dive_participant`, `diver`, `dive_trip`, `dive_site`, and `instructor`. Because `security_invoker = true` is enabled, querying the view automatically enforces the caller's RLS policies on `dive_participant`.
   - **Materialized View:** `mv_monthly_trip_stats` aggregating monthly `total_trips`, `total_participants` (`confirmed`/`attended`), and `total_revenue` (`paid`). Verified live via `\dm` and `REFRESH MATERIALIZED VIEW mv_monthly_trip_stats;` (`24` monthly rows after the Component C dataset load).
2. **Roles & Least-Privilege Grants (4 `NOLOGIN` group roles):**
   - `club_admin`: `ALL PRIVILEGES` on all tables, views, materialized views, sequences, and routines.
   - `club_instructor`: `SELECT` on reference/training/trip tables and views; `INSERT, UPDATE` on `training_test`; `SELECT, UPDATE` on `dive_participant` (scoped by RLS); `EXECUTE` on `check_training_prerequisite` and `get_trip_stats`.
   - `club_staff`: `SELECT` on reference/equipment tables and views; `SELECT, UPDATE` on `dive_trip` (required for `SELECT ... FOR UPDATE`); `SELECT, INSERT, UPDATE` on `dive_participant`, `payment`, `equipment_loan`; `EXECUTE` on `book_dive_trip`, `check_training_prerequisite`, and `get_trip_stats`.
   - `club_diver`: `SELECT` on `dive_site`, `dive_trip`, and `dive_participant` (scoped by RLS).
   Default `PUBLIC` privileges on tables, sequences, and routines are explicitly revoked.
3. **Row-Level Security (`ENABLE` + `FORCE ROW LEVEL SECURITY` on `dive_participant`):**
   - `pol_admin_all_participants` (`FOR ALL TO club_admin USING (true)`)
   - `pol_staff_all_participants` (`FOR ALL TO club_staff USING (true)`)
   - `pol_instructor_own_trips_select` (`FOR SELECT TO club_instructor` matching `dive_trip.instructor_id = NULLIF(current_setting('app.current_instructor_id', true), '')::INT`)
   - `pol_instructor_own_trips_update` (`FOR UPDATE TO club_instructor` with matching `USING` and `WITH CHECK`)
   - `pol_diver_own_participants` (`FOR SELECT TO club_diver` matching `diver_id = NULLIF(current_setting('app.current_diver_id', true), '')::INT`)
   Live verification confirmed `club_instructor` (`id = 1`) sees only the `6` seeded participants on trips `1, 3, 10` (both directly and via `v_trip_participants`), updates own-trip rows (`UPDATE 1`) while updating `0` rows on other trips, and returns `0` rows when `app.current_instructor_id` is unset (fail-closed); `club_diver` (`id = 1`) sees only `1` row; and `club_staff` can call `book_dive_trip` while `club_diver` is rejected with `permission denied for procedure book_dive_trip`.

---

## 4. Component B — MongoDB NoSQL Store

### 4.1 Native Document Model & Cross-Engine Referencing

`mongo/01_seed_trip_reports.js` populates `diving_club.trip_reports` with **10,000 semi-structured documents**. Each document embeds nested snapshots (`site`, `instructor`, `sea_conditions`, `weather_observations`, `instructor_debriefing`) and variable-length arrays (`participants_summary`, `wildlife_sightings`, `incident_logs`) while referencing PostgreSQL identifiers (`trip_id`, `site.site_id`, `instructor.instructor_id`, `participants_summary.diver_id`).

**ID traceability note (consistent with the MongoDB justification):** `site.site_id`, `instructor.instructor_id`, and `participants_summary.diver_id` are canonical PostgreSQL seed IDs. The first 10 MongoDB reports reuse `trip_id` values `1–10` and use canonical PostgreSQL `dive_trip` metadata for those IDs (site/instructor references, trip date, trip type). The remaining report content is synthetically generated for representative volume. Reports 11–10000 use synthetic historical `trip_id` values (`1011–11000`, from `1000 + report_id` for reports 11–10000) and do not correspond to PostgreSQL `dive_trip` rows. No cross-database foreign key is enforced; identifier/metadata traceability is explicit for the first 10, while PostgreSQL remains the transactional source of truth.

### 4.2 Why MongoDB Fits `trip_reports` (Access Patterns & PostgreSQL Trade-Offs)

- **Access Patterns:**
  1. **Single-read site debriefing lookup (`Q1`):** Retrieve full trip reports (site metadata, instructor summary, sea/weather conditions, participant depths, sightings, incidents) filtered by `site.site_id` and sorted by `trip_date DESC` in one query (`Q1`).
  2. **Array element filtering (`Q2`, `Q4`):** Search inside `wildlife_sightings.species` or locate trips with non-empty `incident_logs`.
  3. **Nested environmental range queries (`Q3`):** Filter on `sea_conditions.visibility_m` and `sea_conditions.water_temperature_c`.
  4. **Analytical aggregation (`Q5`):** Unwind `wildlife_sightings` across 10,000 documents to rank marine species abundance and average observation depth per site.
- **What We Would Lose Keeping `trip_reports` in PostgreSQL:**
  - *Normalized relational decomposition* would scatter one debriefing across 5+ child tables (`report_weather`, `report_sea`, `report_sightings`, `report_incidents`, `report_participant_depths`), forcing multi-way `JOIN`s on every report read and schema migrations whenever environmental sensors or debrief fields evolve.
  - *Storing everything in a PostgreSQL `JSONB` column:* PostgreSQL `JSONB` supports nested data, querying, indexing, and aggregation, but for this project's debrief/history access patterns MongoDB is a more natural and ergonomic fit (embedded arrays/objects, array-level `$unwind`/`$group`/`$sort` pipelines, and straightforward multikey indexing over embedded arrays). A JSONB-only design would also mix large semi-structured debrief documents into PostgreSQL's transactional heap/WAL alongside ACID booking/payment workflows.

### 4.3 Indexes & Implemented Queries (`Q1`–`Q5`)

Indexes created on `trip_reports` (`mongo/01_seed_trip_reports.js`): `_id_` (default), `{ "site.site_id": 1 }` (`site.site_id_1`), `{ "wildlife_sightings.species": 1 }` (`wildlife_sightings.species_1`), and `{ "sea_conditions.visibility_m": 1, "sea_conditions.water_temperature_c": 1 }` (`sea_conditions.visibility_m_1_sea_conditions.water_temperature_c_1`).

| Query | Script | Operation & Observed Result (on 10,000 docs) |
|---|---|---|
| **Q1** | `mongo/queries_A.js` | Filter `{ "site.site_id": 1 }`, project summary fields, sort `trip_date: -1`, limit `5` → returned 5 latest reports for *Baie de Collo*. |
| **Q2** | `mongo/queries_A.js` | Multikey array query `{ "wildlife_sightings.species": "Caretta caretta (Sea Turtle)" }`, limit `5` → returned 5 matching reports. |
| **Q3** | `mongo/queries_A.js` | Compound index range query `visibility_m >= 15` and `water_temperature_c` in `[20, 27]`, limit `10` → returned 10 matching reports. |
| **Q4** | `mongo/queries_B.js` | `countDocuments({ "incident_logs.0": { $exists: true } })` + sample 5 → **1,250** reports with logged incidents. |
| **Q5** | `mongo/queries_B.js` | Aggregation pipeline (`$unwind` → `$group` → `$sort` → `$limit` → `$project`) → top 10 site/species pairs (e.g., *Crique de Tipaza* / *Diplodus sargus (White Seabream)*: `668` sightings, `3,340` individuals, `8m` avg depth). |

---

## 5. Component C — Performance & Tuning Study

### 5.1 Bulk Data Generation Strategy

`postgres/05a_perf_volume_and_before.sql` preserves all seed rows and scales the database via `generate_series` to:
- `diver`: **10,000** rows
- `dive_trip`: **20,000** rows
- `dive_participant`: **1,100,015** rows (using a bijective modular mapping `(11 + t_idx, 21 + ((t_idx + k) % 9980))` to guarantee `uq_trip_diver` uniqueness; `trg_validate_participant_buddy` disabled only during bulk `INSERT` where `buddy_diver_id IS NULL`, then immediately re-enabled)
- `payment`: **1,100,015** rows (1:1 with `dive_participant`)

`VACUUM ANALYZE` and `CHECKPOINT` run before measurements in both `05a` and `05b` so planner statistics and the Visibility Map are current and dirty bulk-write buffers do not distort read timings.

### 5.2 Measured Before vs. After `EXPLAIN (ANALYZE, BUFFERS)` Results

| Query | Plan Before | Time Before | Buffers Before | Plan After | Time After | Buffers After | Speedup |
|---|---|---:|---:|---|---:|---:|---:|
| **Q1:** `dive_participant.tags @> ARRAY['full_rental', 'bapteme']` (2,202 rows) | `Gather` + `Parallel Seq Scan` on `dive_participant` | **299.509 ms** | `hit=9477 read=7476` (**16,953**) | `Bitmap Heap Scan` + `Bitmap Index Scan` (`idx_participant_tags_gin`) | **50.231 ms** | `hit=1352 read=917` (**2,269**) | **5.96x** (-83.2% time) |
| **Q2:** Open `dive_trip` (`dt.status = 'open' AND dt.trip_date >= TIMESTAMP '2026-06-01 00:00:00' AND dt.trip_date < TIMESTAMP '2026-09-01 00:00:00'`) + participant counts (248 trips / 13,376 rows) | `Hash Right Join` (`Seq Scan` on `dive_participant` + `Seq Scan` on `dive_trip`) | **392.255 ms** | `hit=9703 read=7189` (**16,892**) | `Nested Loop Left Join` (`Bitmap Index Scan` on `idx_dive_trip_status_date` + `Index Only Scan` on `idx_participant_trip_status`, `Heap Fetches: 0`) | **10.061 ms** | `hit=716 read=207` (**923**) | **38.99x** (-97.4% time) |
| **Q3:** `payment_status = 'pending' AND payment_date >= '2026-09-01' ORDER BY payment_date DESC` (3,142 rows) | `Gather Merge` + `Sort` + `Parallel Seq Scan` on `payment` | **113.867 ms** | `hit=4776 read=4542` (**9,318**) | `Index Scan` (`idx_payment_status_date`, zero `Sort`) | **8.604 ms** | `hit=1962 read=1186` (**3,148**) | **13.23x** (-92.4% time) |

### 5.3 Storage & Write-Amplification Trade-Offs

Measured relation sizes from `postgres/05b_perf_after.sql`:

| Table | Heap Size | Total Index Size | Total Relation Size | New Component C Indexes |
|---|---:|---:|---:|---|
| `dive_participant` | 130 MB | 62 MB | 192 MB | `idx_participant_trip_status` (`8,056 kB` B-tree), `idx_participant_tags_gin` (`2,528 kB` GIN) |
| `payment` | 72 MB | 55 MB | 127 MB | `idx_payment_status_date` (`8,160 kB` B-tree) |
| `dive_trip` | 1,800 kB | 664 kB | 2,496 kB | `idx_dive_trip_status_date` (`208 kB` B-tree) |
| `diver` | 1,096 kB | 1,104 kB | 2,232 kB | — |
| `dive_site` | 8,192 bytes | 48 kB | 96 kB | `idx_dive_site_features_gin` (`16 kB` GIN) |

- **Storage cost:** Indexes represent **47.7%** of heap size on `dive_participant` and **76.4%** on `payment` (including PK and FK uniqueness constraints).
- **Write amplification:** Every `INSERT` into `dive_participant` now updates 4 indexes instead of 2, and `UPDATE`s modifying `tags` or `booking_status` forfeit PostgreSQL HOT (Heap-Only Tuple) optimization.
- **GIN cost:** A GIN index maps each individual element of `TEXT[]` to posting lists/trees rather than indexing one key per row. Although compact (`2,528 kB`) due to a bounded tag vocabulary, GIN writes are heavier than B-tree writes (buffered via `fastupdate` pending lists and flushed during `VACUUM`), so GIN is justified only where `@>` / `&&` read frequency outweighs write throughput.

---

## 6. Reflection & Future Improvements

1. **Cross-Engine Synchronization:** Currently `trip_reports` documents in MongoDB reference PostgreSQL IDs (`trip_id`, `site_id`, `instructor_id`, `diver_id`) by application convention. In production, a **transactional outbox** table in PostgreSQL paired with CDC (e.g., Debezium) would guarantee eventual consistency when a trip completes or a diver is renamed.
2. **Unique Index on Materialized View:** Adding `CREATE UNIQUE INDEX idx_mv_monthly_trip_stats_month ON mv_monthly_trip_stats (trip_month);` would allow `REFRESH MATERIALIZED VIEW CONCURRENTLY` without blocking concurrent `SELECT` readers.
3. **Authentication & Connection Pooling:** The security model defines `NOLOGIN` group roles (`club_admin`, `club_instructor`, `club_staff`, `club_diver`). A production deployment would provision per-service or per-user `LOGIN` roles behind PgBouncer, with the application layer setting `SET LOCAL app.current_instructor_id` / `app.current_diver_id` per transaction.
4. **Temporal Partitioning:** As `dive_participant` and `payment` grow into tens of millions of rows across seasons, range partitioning by `booked_at` / `payment_date` (quarterly or yearly) would keep active indexes small and allow archival of closed seasons.
5. **Migration Tooling:** Managing numbered SQL scripts (`01a`..`05b`) works cleanly for a capstone lab, while a production team would adopt versioned schema migrations (Flyway or Liquibase) and automated CI checks on every pull request.
