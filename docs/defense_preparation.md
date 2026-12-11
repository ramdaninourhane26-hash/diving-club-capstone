# Defense Preparation — Diving Club Capstone

**Project:** Diving Club Management System (Polyglot Persistence)
**Course:** Advanced Databases (UEF11) — Université Constantine 2
**Scope:** Defense Q&A verified against the repository implementation and live execution on `advdb-postgres` (`diving_club_verify`) and `advdb-mongo`.

---

## How to use this document

- Answer first with the short answer.
- Then give the technical reason.
- If needed, use the simple-language explanation.
- Do not claim a demo/test was executed unless you personally ran it.

---

## 1) PostgreSQL — Schema and Design

### Q1. What is the domain of your project?
**Short answer:** A CMAS-based diving club that manages divers, instructors, certifications, training, dive sites/trips, bookings, equipment loans, and payments, plus post-dive debriefing reports.

**Technical points:**
- PostgreSQL stores the transactional/structured core (12 tables).
- MongoDB stores semi-structured trip debriefing reports (`trip_reports`).

**Simple language:** PostgreSQL handles the “official records and money/bookings”; MongoDB handles “flexible dive reports”.

### Q2. Explain the 12 PostgreSQL tables.
**Short answer:** The schema is split into people/certification/training (1-6) and operations/logistics (7-12).

**Tables (actual names):**
1. `diver` — diver identity/profile, client type (`tourist`/`member`), status.
2. `instructor` — instructor identity and CMAS monitor level (`M1`/`M2`).
3. `certification_level` — CMAS levels (`P1`,`P2`,`P3`) with max depth and prerequisite.
4. `diver_certification` — which diver holds which level, validity/dates/certificate ref.
5. `training_enrollment` — diver enrollment for a target level with instructor and status.
6. `training_test` — test/evaluation results for an enrollment.
7. `dive_site` — site data including `gps_point` coordinates and `features TEXT[]`.
8. `dive_trip` — scheduled trip (site/instructor/date/type/depth/capacity/status).
9. `dive_participant` — booking/attendance row linking diver to trip (plus buddy/tags).
10. `equipment` — inventory item, condition, inspection dates.
11. `equipment_loan` — loan of equipment to a participant.
12. `payment` — payment record linked to a participant.

**Simple language:** Tables 1-6 define “who can dive/train”; tables 7-12 manage “where/when they dive and what they rent/pay”.

### Q3. Explain the main relationships (PK/FK).
**Short answer:** The model is centered on `diver`, `dive_trip`, and `dive_participant`.

**Key relationships:**
- `certification_level.prerequisite_level_id -> certification_level.level_id` (self-FK for P1->P2->P3 chain).
- `diver_certification.diver_id -> diver.diver_id`; `diver_certification.level_id -> certification_level.level_id`.
- `training_enrollment` references `diver`, `certification_level` (target), `instructor`.
- `training_test` references `training_enrollment` and `instructor`.
- `dive_trip` references `dive_site`, `instructor`, and optionally `certification_level` (target level).
- `dive_participant` references `dive_trip`, `diver`, and optional buddy `diver`.
- `equipment_loan` references `equipment` and `dive_participant`.
- `payment.participant_id` references `dive_participant` (and is UNIQUE).

**Simple language:** A diver books a trip through `dive_participant`; that booking can then have a loan and a payment.

### Q4. What are important CHECK/UNIQUE constraints and why?
**Examples (actual):**
- `diver.email` UNIQUE; `client_type` CHECK (`tourist`/`member`); membership-date consistency CHECK.
- `instructor.email` and `qualification_ref` UNIQUE; level CHECK (`M1`/`M2`).
- `certification_level.code` UNIQUE + prerequisite/depth rules; DB trigger enforces exact mapping (`P1` none, `P2->P1`, `P3->P2`) and blocks self/invalid mappings.
- `diver_certification` UNIQUE (`diver_id`,`level_id`,`date_obtained`) and UNIQUE `certificate_ref`.
- `training_test.score` CHECK 0..100; result CHECK (`passed`/`failed`).
- `dive_site` UNIQUE name; GPS bounds CHECK; depth/difficulty CHECK.
- `dive_trip` CHECK enforces `exploration` (`<= 12m`) vs `training` rules; DB triggers enforce `planned_max_depth <= dive_site.site_max_depth` for all trips, `planned_max_depth <= certification_level.configured_max_depth` for training trips, and prevent lowering site or level max depths below existing trips.
- `dive_participant` UNIQUE (`trip_id`,`diver_id`) and CHECK prevents self-buddy.
- `equipment` UNIQUE serial; inspection date CHECK.
- `equipment_loan` status CHECK and date CHECK.
- `payment` UNIQUE (`participant_id`) and `amount > 0` CHECK.

**Why it matters:** Constraints enforce business rules in the database, not only in application code.

### Q5. Explain the `gps_point` composite type.
**Short answer:** `gps_point` is a PostgreSQL composite type with `latitude` and `longitude` used by `dive_site.coordinates`.

**Technical points:**
- Defined in `01b_schema_B.sql` as `(latitude NUMERIC(9,6), longitude NUMERIC(9,6))`.
- `dive_site.coordinates` uses this type.
- `chk_gps_bounds` validates latitude/longitude ranges.

**Simple language:** Instead of two unrelated columns, the coordinates are stored as one “GPS value”.

### Q6. Explain the arrays and why they are used.
**Short answer:** Arrays store small multi-valued attributes that naturally belong to one row.

**Actual arrays:**
- `dive_site.features TEXT[]` (e.g., reef, cave, wreck, calm_water).
- `dive_participant.tags TEXT[]` (e.g., full_rental, bapteme, photo).

**Why arrays here:** They avoid extra junction tables for simple tags/features and support containment queries (`@>`).

**Simple language:** One site can have several features; one booking can have several tags.

### Q7. Why was table inheritance excluded?
**Short answer:** Because PostgreSQL table inheritance does not propagate PK/UNIQUE/FK constraints the way this project needs.

**Technical points (project decision):**
- `diver` and `instructor` look similar, but inheritance would weaken referential integrity.
- The project uses separate normalized tables with explicit constraints instead.

**Simple language:** Inheritance looked convenient, but it would make key/foreign-key safety less reliable.

### Q8. How does the design support 3NF?
**Short answer:** Each table stores one entity/relationship, attributes depend on the key, and repeating groups were avoided.

**Examples:**
- Certification levels are separated from diver certifications.
- Trip/site/instructor/payment/loan are separated into their own tables.
- Multi-valued simple tags/features use arrays (a deliberate PostgreSQL feature) while core entities remain normalized.

**Simple language:** We split data into the right tables so updates are consistent and duplication is reduced.

---

## 2) PostgreSQL — Logic, Transactions, Security

### Q9. Explain the SQL functions.
**Actual functions (main):**
- `check_training_prerequisite(p_diver_id, p_target_level_id)` (`03a_logic_A.sql`)
  - Returns boolean.
  - Finds prerequisite level; if none (P1) returns true.
  - Otherwise checks for a valid, non-expired `diver_certification`.
- `get_trip_stats(p_trip_id)` (`03a_logic_A.sql`)
  - Returns `trip_id` and `participant_count`.
  - Counts distinct divers in `dive_participant` for that trip.

**Also present:** trigger/validation functions (`trg_check_training_prerequisite`, `fn_validate_certification_level_prerequisite`, `fn_validate_diver_certification_prerequisite`, `fn_validate_equipment_loan`, `fn_validate_participant_buddy`, `fn_validate_dive_trip_training_depth`, `fn_validate_certification_level_max_depth_update`, `fn_validate_dive_site_max_depth_update`).

### Q10. Explain the triggers and what they prevent.
**Actual triggers (8 total across `03a_logic_A.sql` and `03b_logic_B.sql`):**
- `before_training_enrollment_check` on `training_enrollment` (`BEFORE INSERT OR UPDATE`)
  - Calls `check_training_prerequisite`; blocks enrollment without a valid, non-expired prerequisite certification.
- `trg_validate_certification_level_prerequisite` on `certification_level` (`BEFORE INSERT OR UPDATE`)
  - Enforces exact CMAS progression (`P1` none, `P2 -> P1`, `P3 -> P2`) and rejects self-references or mismatched mappings.
- `trg_validate_diver_certification_prerequisite` on `diver_certification` (`BEFORE INSERT OR UPDATE`)
  - Prevents awarding `P2`/`P3` without a valid prerequisite held by the same diver, and blocks invalidating a prerequisite while a dependent higher-level certification remains valid.
- `trg_validate_equipment_loan` on `equipment_loan` (`BEFORE INSERT OR UPDATE`)
  - Locks the `equipment` row (`FOR UPDATE`) and blocks the loan if condition is not `good`, inspection is expired, or another active loan exists.
- `trg_validate_participant_buddy` on `dive_participant` (`BEFORE INSERT OR UPDATE`)
  - Ensures an assigned buddy is already `confirmed` or `attended` on the same trip.
- `trg_validate_dive_trip_training_depth` on `dive_trip` (`BEFORE INSERT OR UPDATE`)
  - Enforces at DB level that all trips satisfy `planned_max_depth <= dive_site.site_max_depth` and training trips also satisfy `planned_max_depth <= certification_level.configured_max_depth`.
- `trg_validate_certification_level_max_depth_update` on `certification_level` (`BEFORE UPDATE OF configured_max_depth`)
  - Prevents lowering a level's `configured_max_depth` below existing training trips referencing that level.
- `trg_validate_dive_site_max_depth_update` on `dive_site` (`BEFORE UPDATE OF site_max_depth`)
  - Prevents lowering a site's `site_max_depth` below existing trips planned at that site.

**Simple language:** Triggers are automatic guards that stop invalid certification progressions, unsafe depths, expired equipment loans, or missing buddies before data is saved.

### Q11. Explain `book_dive_trip` step by step.
**Procedure:** `book_dive_trip(...)` in `03b_logic_B.sql`.

**Steps (actual):**
1. Lock the target `dive_trip` row (`SELECT ... FOR UPDATE`).
2. Validate trip exists and is `open`; validate diver exists and is `active`.
3. Count current confirmed/attended participants and reject if full.
4. If training trip: check planned depth vs level max and call `check_training_prerequisite`.
5. Insert `dive_participant` as `confirmed`.
6. Insert initial `payment` row as `pending`.
7. Raise notice with remaining spots.

**Simple language:** It locks the trip, checks all rules, then creates the booking and payment together.

### Q12. What concurrency anomaly does the project prevent?
**Short answer:** **Write-Skew / Concurrent Overbooking** (check-then-insert race on available trip capacity) under `READ COMMITTED`, prevented by `SELECT ... FOR UPDATE` on the `dive_trip` parent row.

**Problem scenario (trip 10 example):**
- Capacity = 2, current confirmed = 1.
- Two sessions read “1 seat left” at the same time.
- Without locking, both insert and capacity becomes exceeded.

**Prevention:** `SELECT ... FOR UPDATE` on the `dive_trip` row in `book_dive_trip` serializes concurrent bookings for the same trip.

**Simple language:** The first booking locks the trip; the second must wait and then sees the trip is full.

### Q13. Why `SELECT ... FOR UPDATE` and not only a UNIQUE constraint?
**Short answer:** UNIQUE prevents duplicate rows, not capacity overbooking by different divers.

**Technical point:**
- `UNIQUE(trip_id, diver_id)` stops the same diver booking twice.
- It does not stop two different divers from both booking the last remaining spot.

### Q14. Explain the view and materialized view.
- `v_trip_participants` (view, `security_invoker = true`)
  - Joins participant, diver, trip, site, instructor for readable booking/trip reporting.
  - `security_invoker = true` means caller permissions/RLS apply.
- `mv_monthly_trip_stats` (materialized view)
  - Monthly aggregates: total trips, total participants (confirmed/attended), total paid revenue.
  - Must be refreshed to see new data after loads.

**Refresh command:** `REFRESH MATERIALIZED VIEW mv_monthly_trip_stats;`

### Q15. Explain roles, GRANT/REVOKE, and RLS.
**Roles (NOLOGIN):** `club_admin`, `club_instructor`, `club_staff`, `club_diver`.

**Privileges (high level):**
- Admin: all privileges.
- Instructor: read operational/training data, insert/update training tests, update participants on own trips (RLS-limited).
- Staff: manage bookings/payments/loans and read needed references.
- Diver: limited SELECT access (dive_site/dive_trip/dive_participant). RLS further limits which `dive_participant` rows are visible (own rows only).

**RLS (`dive_participant`):**
- Enabled and forced on `dive_participant` only (not on all tables).
- Admin/staff RLS policies allow full access to `dive_participant` rows (within their granted privileges).
- Instructor policies allow only rows for trips assigned to current instructor (`app.current_instructor_id`).
- Diver policy allows only own rows (`app.current_diver_id`).

**Simple language:** Roles define what actions are allowed; RLS defines which rows a user can see/change.

---

## 3) MongoDB — Model and Queries

### Q16. Why MongoDB for trip reports?
**Short answer:** Trip reports are semi-structured documents with nested objects and variable-length arrays.

**Actual Mongo data (`trip_reports`):**
- Nested: `site`, `instructor`, `sea_conditions`, `weather_observations`, `instructor_debriefing`.
- Arrays: `participants_summary`, `wildlife_sightings`, `incident_logs`.

**Why it fits:** one report can be read/written as one document; fields can vary (especially incidents/observations).

### Q17. Why embedded documents/arrays instead of SQL tables here?
**Short answer:** Because the report is usually consumed as one complete aggregate.

**Trade-off:**
- In SQL normalized form, one report would require 5+ joined child tables and schema migrations as observations evolve.
- PostgreSQL does support `JSONB` with GIN indexing and JSON path queries, so storing reports in `JSONB` is technically possible; however, MongoDB is chosen for cleaner schema evolution, native `$unwind`/`$group` array aggregation ergonomics, and workload isolation (keeping large semi-structured debrief blobs out of the ACID transactional heap/WAL).

### Q18. Explain the seed volume and structure.
**Seed script:** `mongo/01_seed_trip_reports.js`
- Creates 10,000 documents (`TOTAL_DOCS = 10000`, batch insert).
- Generates sites/instructors/species/conditions/participants/sightings/incidents.
- Inserts into `diving_club.trip_reports`.

### Q19. Explain the MongoDB indexes.
**Actual indexes:**
- `{ "site.site_id": 1 }` (supports Q1 site filtering)
- `{ "wildlife_sightings.species": 1 }` (supports Q2 species search)
- `{ "sea_conditions.visibility_m": 1, "sea_conditions.water_temperature_c": 1 }` (supports Q3 conditions filter)

### Q20. Explain Q1-Q5.
- **Q1 (`queries_A.js`)**: find reports for a site (`site.site_id`), project fields, sort by `trip_date` desc, limit 5.
- **Q2 (`queries_A.js`)**: find reports containing a species in `wildlife_sightings.species`, limit 5.
- **Q3 (`queries_A.js`)**: filter by visibility and water temperature range, project key fields, limit 10.
- **Q4 (`queries_B.js`)**: count and sample reports where `incident_logs` exists/non-empty.
- **Q5 (`queries_B.js`)**: aggregation pipeline (`$unwind`, `$group`, `$sort`, `$limit`, `$project`) for top wildlife sightings by site/species.

### Q21. Explain the aggregation pipeline (Q5) simply.
**Simple language:**
- `$unwind` splits each sighting in the array into its own row.
- `$group` counts totals per site+species.
- `$sort` puts biggest totals first.
- `$limit` keeps top 10.
- `$project` formats the output.

### Q22. What about synthetic historical `trip_id` values? (important)
**Short answer:** This is intentional and documented.

**Actual seed behavior:**
- For reports 1–10: `trip_id` values `1–10` are reused and canonical PostgreSQL trip metadata is mapped (`trip_id`, `site`, `instructor`, `trip_date`, `trip_type`). The debrief/report content for those reports remains synthetic.
- For reports 11–10000: `trip_id = 1000 + report_id` (synthetic historical IDs, i.e., `1011–11000`), with synthetic report content.

**Traceability rule:**
- Canonical cross-database IDs: `site.site_id` (`1–6`), `instructor.instructor_id` (`1–5`), `participants_summary.diver_id` (`1–20`).
- `trip_id` `1–10` provide identifier/metadata traceability to the 10 seeded PostgreSQL trips; synthetic trip IDs (`1011–11000`) are not enforced by DB foreign keys and do not correspond to PostgreSQL `dive_trip` rows.

**Simple language:** We reused real IDs and canonical metadata for the first 10 trip reports, while reports 11–10000 use synthetic trip IDs (`1011–11000`) to reach 10,000 documents.


### Q23. Why 1,100,015 participants and 1,100,015 payments?
**Short answer:** To create a realistic large event dataset where missing indexes are visibly costly.

**Actual design (05a):**
- Preserves seed rows.
- Scales to 10,000 divers, 20,000 trips, 1,100,015 participants, 1,100,015 payments.
- Uses `generate_series` (and a uniqueness-safe mapping for participants).

### Q24. What does `EXPLAIN (ANALYZE, BUFFERS)` show?
**Short answer:** The real plan, actual runtime, and buffer I/O behavior.

- `EXPLAIN` = planner’s strategy.
- `ANALYZE` = actually executes and measures.
- `BUFFERS` = shows block reads/hits.

**Simple language:** It tells us what PostgreSQL really did, how long it took, and how much data it touched.

### Q25. Which indexes were added and why?
**GIN indexes:**
- `idx_participant_tags_gin` on `dive_participant(tags)` for `@>` array containment (Q1).
- `idx_dive_site_features_gin` on `dive_site(features)`.

**B-tree indexes:**
- `idx_dive_trip_status_date` on `dive_trip(status, trip_date)` (Q2).
- `idx_participant_trip_status` on `dive_participant(trip_id, booking_status)` (Q2).
- `idx_payment_status_date` on `payment(payment_status, payment_date DESC)` (Q3).

### Q26. Explain the before/after performance results (measured).
**Measured metrics (`diving_club_verify`, 1.1M participants & payments):**
- Q1: `299.509 ms` → `50.231 ms` (**5.96x** faster; buffers `16,953` → `2,269`)
- Q2: `392.255 ms` → `10.061 ms` (**38.99x** faster; `Index Only Scan`, `Heap Fetches: 0`; buffers `16,892` → `923`)
- Q3: `113.867 ms` → `8.604 ms` (**13.23x** faster; `Index Scan`, zero `Sort`; buffers `9,318` → `3,148`)

**Evidence note:** Full raw `EXPLAIN (ANALYZE, BUFFERS)` plans and sizes are stored in `docs/performance_report.md`.

### Q27. What are indexing trade-offs?
**Short answer:** Faster reads, slower/heavier writes, and more storage.

**Actual trade-offs discussed:**
- Extra index storage (index-to-heap overhead shown in report).
- INSERT/UPDATE/DELETE must maintain indexes.
- GIN indexes are good for array containment but have higher write/maintenance cost.

---

## 5) General Defense Questions

### Q28. Why polyglot persistence?
**Short answer:** Because one data model is not best for every workload.

- PostgreSQL: strong integrity, constraints, transactions, joins, security/RLS.
- MongoDB: flexible nested documents and array-oriented aggregation for trip reports.

### Q29. Why not PostgreSQL for everything?
Possible, but trip reports would require many child tables or JSONB-heavy design; either makes report retrieval/evolution less natural for this use case.

### Q30. Why not MongoDB for everything?
MongoDB is not the best fit for strict relational integrity, multi-table transactional booking/payment logic, and fine-grained role/RLS-style controls used in this project.

### Q31. What are the main limitations?
- No automatic cross-database synchronization mechanism (manual/app-level traceability).
- Synthetic historical Mongo trip IDs (`1011–11000`) are not DB-linked to PostgreSQL.
- Runtime validations depend on the standard course Docker lab environment.

### Q32. What would you improve next?
- Add a sync/outbox/CDC mechanism for PostgreSQL->MongoDB.
- Store raw EXPLAIN outputs and screenshots as evidence artifacts.
- Add automated tests and environment bootstrap scripts (within course constraints).
- Add dashboard/API layer and stronger observability.

---

## 6) Quick 30-second closing statement (oral)

“Our project uses PostgreSQL for the transactional diving-club core and MongoDB for flexible trip reports. In PostgreSQL we implemented a normalized 12-table schema, object-relational features, business triggers/functions, a concurrency-safe booking procedure, and RLS security. In MongoDB we modeled 10,000 debriefing documents and implemented 5 queries including aggregation. We also designed a performance study with before/after indexing and discussed trade-offs. The main design principle was to use each database for the workload it handles best.”
