# Final Submission Checklist — Diving Club Capstone

**Project:** Diving Club Management System (Polyglot Persistence)
**Repository:** `diving-club-capstone`
**Review basis:** Static inspection of repository files + official PDF present in `docs/`.
**Important:** Runtime tests are **not** marked DONE unless actually executed.

## Status legend
- **DONE** — Verified from existing files (static evidence).
- **PENDING** — Work still needed.
- **RUNTIME REQUIRED** — Needs PostgreSQL/MongoDB/Docker execution or live environment evidence.
- **OPTIONAL** — Useful, but not required by the official assignment.

---

## 1) Official assignment compliance (static mapping)

| Requirement | Status | Evidence (files) | Notes |
|---|---|---|---|
| Domain chosen and documented | DONE | `README.md`, `docs/final_report.md`, `docs/presentation_slides.md` | CMAS diving club domain. |
| PostgreSQL >= 6 tables in 3NF | DONE | `postgres/01a_schema_A.sql`, `postgres/01b_schema_B.sql`, `docs/ERD.md` | 12 tables total. |
| PK/FK/CHECK/UNIQUE constraints | DONE | `postgres/01a_schema_A.sql`, `postgres/01b_schema_B.sql` | Static inspection only. |
| Composite type | DONE | `postgres/01b_schema_B.sql` (`gps_point`) | Used in `dive_site.coordinates`. |
| Array/collection column | DONE | `postgres/01b_schema_B.sql` (`features`, `tags`) | `TEXT[]`. |
| Inheritance or reasoned exclusion | DONE | `README.md`, `docs/final_report.md`, `docs/presentation_slides.md` | Exclusion documented. |
| >=2 functions, >=1 trigger, >=1 procedure | DONE | `postgres/03a_logic_A.sql`, `postgres/03b_logic_B.sql` | Includes trigger/procedure functions too. |
| Transaction-safe critical operation + anomaly explained | DONE (static) / RUNTIME REQUIRED (demo proof) | `postgres/03b_logic_B.sql`, `docs/final_report.md`, `docs/live_demo_and_qa.md` | `book_dive_trip` + `SELECT ... FOR UPDATE`. |
| View + materialized view | DONE | `postgres/04a_views_roles_A.sql` | `v_trip_participants`, `mv_monthly_trip_stats`. |
| >=3 roles + GRANT/REVOKE + RLS | DONE (static) / RUNTIME REQUIRED (runtime validation) | `postgres/04a_views_roles_A.sql`, `postgres/04b_rls_concurrency_B.sql` | 4 roles + RLS policies. |
| MongoDB implementation (native model) | DONE | `mongo/01_seed_trip_reports.js` | Embedded docs + arrays. |
| Representative Mongo seed data | DONE (static) / RUNTIME REQUIRED (execution) | `mongo/01_seed_trip_reports.js` | 10,000 docs by script design. |
| >=5 meaningful Mongo queries incl. aggregation | DONE | `mongo/queries_A.js`, `mongo/queries_B.js` | Q1-Q5, Q5 aggregation. |
| Mongo indexes + justification | DONE | `mongo/01_seed_trip_reports.js`, `docs/mongodb_justification.md` | 3 indexes. |
| Performance: 3 queries before EXPLAIN (ANALYZE, BUFFERS) | DONE (scripts/docs) / RUNTIME REQUIRED (execution) | `postgres/05a_perf_volume_and_before.sql`, `docs/performance_report.md` | Raw EXPLAIN outputs not stored. |
| B-tree + GIN indexes + after measurements | DONE (scripts/docs) / RUNTIME REQUIRED (execution) | `postgres/05b_perf_after.sql`, `docs/performance_report.md` | GIN + B-tree present. |
| Before/after comparison + trade-off | DONE (docs) | `docs/performance_report.md`, `docs/final_report.md` | Metrics documented; evidence caveat noted. |
| README with exact execution instructions | DONE (static) | `README.md` | Includes clean rebuild commands; compose location generic (not inventable). |
| Clean rebuild from `docker compose down -v` then up | DONE (documented) / RUNTIME REQUIRED (actual rebuild) | `README.md` | Command sequence documented with warning. |
| ERD / relational schema deliverable | DONE | `docs/ERD.md` | ERD present (Markdown). |
| Reproducible seed data (SQL + MongoDB) | DONE (static) / RUNTIME REQUIRED (execution) | `postgres/02a_seed_A.sql`, `postgres/02b_seed_B.sql`, `mongo/01_seed_trip_reports.js` | Seed scripts present; execution not rerun in this audit. |
| Event table / equivalent slow-query demonstration | NOT VERIFIED (static inspection only) | `postgres/05a_perf_volume_and_before.sql`, `postgres/05b_perf_after.sql`, `docs/performance_report.md` | Scaled event tables (`dive_participant`, `payment`) and before/after EXPLAIN scripts are present; not marked DONE because live slow-query execution/evidence was not verified in this audit. |
| Demo instructions and screenshots deliverable | PARTIAL | `docs/live_demo_and_qa.md`, `docs/final_demo_checklist.md`, `README.md` | Instructions present; screenshots not found. |
| All group members able to explain contributions | PENDING / RUNTIME REQUIRED (oral) | `docs/final_report.md` (contribution table), `docs/defense_preparation.md` | Contributions documented; oral readiness not verifiable from files. |
| Report (8-15 pages) | PENDING | `docs/final_report.md` | Content complete; rendered page count not verified. |
| Slides (10-15) | DONE (content count) / PENDING (export format) | `docs/presentation_slides.md` | 13 slides in Markdown; no PPTX/PDF. |
| Oral defense + live demo readiness | PENDING / RUNTIME REQUIRED | `docs/live_demo_and_qa.md`, `docs/defense_preparation.md`, `docs/final_demo_checklist.md` | Needs rehearsal + live environment. |

---

## 2) Deliverables checklist

### Source / implementation files
- [x] **DONE** — PostgreSQL schema scripts (`postgres/01a_schema_A.sql`, `01b_schema_B.sql`)
- [x] **DONE** — PostgreSQL seed scripts (`postgres/02a_seed_A.sql`, `02b_seed_B.sql`)
- [x] **DONE** — PostgreSQL logic scripts (`postgres/03a_logic_A.sql`, `postgres/03b_logic_B.sql`)
- [x] **DONE** — PostgreSQL security/views scripts (`postgres/04a_views_roles_A.sql`, `postgres/04b_rls_concurrency_B.sql`)
- [x] **DONE** — PostgreSQL performance scripts (`postgres/05a_perf_volume_and_before.sql`, `postgres/05b_perf_after.sql`)
- [x] **DONE** — MongoDB seed script (`mongo/01_seed_trip_reports.js`)
- [x] **DONE** — MongoDB query scripts (`mongo/queries_A.js`, `mongo/queries_B.js`)

### Documentation / deliverables
- [x] **DONE** — `README.md`
- [x] **DONE** — `docs/ERD.md`
- [x] **DONE** — `docs/final_report.md` (Markdown content)
- [x] **DONE** — `docs/presentation_slides.md` (Markdown, 13 slides)
- [x] **DONE** — `docs/mongodb_justification.md`
- [x] **DONE** — `docs/performance_report.md`
- [x] **DONE** — `docs/live_demo_and_qa.md`
- [x] **DONE** — `docs/defense_preparation.md` (created)
- [x] **DONE** — `docs/final_demo_checklist.md` (created)
- [x] **DONE** — `docs/submission_checklist.md` (this file)
- [ ] **PENDING** — Final report PDF/export (if required by submission channel)
- [ ] **PENDING** — Presentation PPTX/PDF export (`docs/Diving_Club_Capstone_Presentation.pptx` proposed)
- [ ] **PENDING / RUNTIME REQUIRED** — Screenshots (only after real demo/execution)
- [ ] **PENDING / RUNTIME REQUIRED** — Raw EXPLAIN output evidence files (optional but useful)

---

## 3) Performance evidence checklist

- [x] **DONE** — Performance scripts exist (`05a`, `05b`).
- [x] **DONE** — Metrics and before/after table documented in `docs/performance_report.md`.
- [x] **DONE** — Report states raw EXPLAIN outputs are not stored in repo.
- [ ] **RUNTIME REQUIRED** — Capture raw EXPLAIN (ANALYZE, BUFFERS) outputs in a live run.
- [ ] **OPTIONAL** — Save raw outputs to a doc file (e.g., `docs/performance_raw_outputs.md`) after approval.

---

## 4) Demo & defense readiness

- [x] **DONE** — Demo instructions documented (`docs/live_demo_and_qa.md`, README).
- [x] **DONE** — Final demo checklist prepared (`docs/final_demo_checklist.md`).
- [x] **DONE** — Defense Q&A preparation prepared (`docs/defense_preparation.md`).
- [ ] **RUNTIME REQUIRED** — Rehearse manual 2-terminal concurrency demo on seeded DB.
- [ ] **RUNTIME REQUIRED** — Rehearse RLS demo with `SET LOCAL ROLE` / `app.current_*`.
- [ ] **RUNTIME REQUIRED** — Rehearse Mongo Q1-Q5 on running Mongo container.
- [ ] **PENDING** — Confirm both team members can explain all parts.

---

## 5) GitHub / repository hygiene

- [x] **DONE** — `.gitignore` exists (ignores `.DS_Store`, logs, zip, Thumbs.db, `.env`).
- [x] **DONE** — No obvious temp files found by static scan.
- [ ] **PENDING** - Review modified docs before commit (5 tracked modified Markdown files, 3 new untracked Markdown files, and 1 untracked official assignment PDF).
- [ ] **PENDING** — Decide whether to include `docs/Final_Project_Polyglot_Capstone.pdf` (currently untracked).
- [ ] **PENDING** — Decide whether to include new docs (`defense_preparation.md`, `final_demo_checklist.md`, `submission_checklist.md`).
- [ ] **PENDING** — Do not commit/push without explicit approval.

**Suggested safe commit scope (after approval):**
- `README.md`
- `docs/final_report.md`
- `docs/live_demo_and_qa.md`
- `docs/mongodb_justification.md`
- `docs/performance_report.md`
- `docs/defense_preparation.md`
- `docs/final_demo_checklist.md`
- `docs/submission_checklist.md`
- `docs/Final_Project_Polyglot_Capstone.pdf` (only if course policy allows sharing/including it)

**Suggested commit message (proposal only):**
`docs: finalize capstone documentation and submission checklists`

---

## 6) Phase 6 implementation consistency fixes (static only)

- [x] **DONE (static)** - I1: `mongo/01_seed_trip_reports.js` maps canonical PostgreSQL trip metadata for reports 1-10 (trip/site/instructor/date/type) using a fixed mapping from `postgres/02b_seed_B.sql`; reports 11-10000 remain synthetic (`trip_id = 1000 + report_id`).
- [x] **DONE (static)** - I2: `certification_level` DB trigger enforces exact prerequisite mapping (`P1` none, `P2->P1`, `P3->P2`), rejects self/invalid mappings.
- [x] **DONE (static)** - I3: `diver_certification` DB trigger rejects P2/P3 awards without a valid, non-expired prerequisite held by the same diver; blocks invalid prerequisite invalidation while dependent valid higher cert exists.
- [x] **DONE (static)** - I4: `dive_trip` DB trigger enforces training `planned_max_depth <= certification_level.configured_max_depth`; `certification_level` max-depth update guard prevents lowering below existing training trips.
- [ ] **RUNTIME REQUIRED** - Execute prepared SQL/Mongo validation cases in a healthy Docker environment (no runtime execution performed in this phase).

## 7) Final sign-off (before submission)

- [ ] **PENDING** — Team confirms report/slides match final code.
- [ ] **PENDING** — Team confirms page/slide counts in final export format.
- [ ] **RUNTIME REQUIRED** — Live demo smoke test completed on standard lab environment.
- [ ] **PENDING** — Final GitHub repo state reviewed (no unintended files).
- [ ] **PENDING** — Submission package uploaded/submitted per course instructions.
