# Final Submission Checklist — Diving Club Capstone

**Project:** Diving Club Management System (Polyglot Persistence)
**Repository:** `diving-club-capstone`
**Review basis:** Static inspection of repository files + live verification on `advdb-postgres` (`diving_club_verify`) and `advdb-mongo` (`diving_club`).
**Important:** Only tests actually executed against `advdb-postgres` and `advdb-mongo` are marked **DONE (verified live)**. Manual exports and oral rehearsal remain **PENDING**.

## Status legend
- **DONE (verified live)** — Executed and observed against `advdb-postgres` (`diving_club_verify`) or `advdb-mongo`.
- **DONE (static)** — Verified from existing files (static evidence).
- **PENDING** — Manual work still needed (exports, screenshots, Git commit/push, oral rehearsal).
- **PARTIAL** — Partially implemented or has an open edge-case gap noted below.
- **OPTIONAL** — Useful, but not required by the official assignment.

---

## 1) Official assignment compliance (static mapping)

| Requirement | Status | Evidence (files) | Notes |
|---|---|---|---|
| Domain chosen and documented | DONE | `README.md`, `docs/final_report.md`, `docs/presentation_slides.md` | CMAS diving club domain. |
| PostgreSQL >= 6 tables in 3NF | DONE | `postgres/01a_schema_A.sql`, `postgres/01b_schema_B.sql`, `docs/ERD.md` | 12 tables total. |
| PK/FK/CHECK/UNIQUE constraints | DONE (verified live) | `postgres/01a_schema_A.sql`, `postgres/01b_schema_B.sql` | 12 tables verified via `01a`–`04b` (`-v ON_ERROR_STOP=1`) + constraint rejection tests. |
| Composite type | DONE (verified live) | `postgres/01b_schema_B.sql` (`gps_point`) | Used in `dive_site.coordinates`. |
| Array/collection column | DONE (verified live) | `postgres/01b_schema_B.sql` (`features`, `tags`) | `TEXT[]` + GIN `@>` verified. |
| Inheritance or reasoned exclusion | DONE (static) | `README.md`, `docs/final_report.md`, `docs/presentation_slides.md` | Exclusion documented. |
| >=2 functions, >=1 trigger, >=1 procedure | DONE (verified live) | `postgres/03a_logic_A.sql`, `postgres/03b_logic_B.sql` | 11 routines (2 functions, 8 trigger functions, 1 procedure) + 8 triggers verified (`P1->P2->P3`, `planned_max_depth <= site_max_depth` & `<= configured_max_depth`, enrollment, buddy, equipment loan). |
| Transaction-safe critical operation + anomaly explained | DONE (verified live) | `postgres/03b_logic_B.sql`, `docs/final_report.md`, `docs/live_demo_and_qa.md` | `book_dive_trip` (`SELECT ... FOR UPDATE`) tested live with 2 concurrent sessions on `trip_id = 10` (`Write-Skew / Concurrent Overbooking` prevented). |
| View + materialized view | DONE (verified live) | `postgres/04a_views_roles_A.sql` | `\dv` (`v_trip_participants`), `\dm` (`mv_monthly_trip_stats`), `REFRESH MATERIALIZED VIEW` -> 24 rows. |
| >=3 roles + GRANT/REVOKE + RLS | DONE (verified live) | `postgres/04a_views_roles_A.sql`, `postgres/04b_rls_concurrency_B.sql` | 4 roles + 5 RLS policies tested live (`club_admin`, `club_staff`, `club_instructor`, `club_diver`, fail-closed unset GUC, `GRANT`/`REVOKE` denials). |
| MongoDB implementation (native model) | DONE (verified live) | `mongo/01_seed_trip_reports.js` | Embedded docs + arrays; UTF-8 site names fixed. |
| Representative Mongo seed data | DONE (verified live) | `mongo/01_seed_trip_reports.js` | 10,000 docs verified; reports 1–10 match PG `dive_trip` 1–10; reports 11–10000 use `trip_id` 1011–11000. |
| >=5 meaningful Mongo queries incl. aggregation | DONE (verified live) | `mongo/queries_A.js`, `mongo/queries_B.js` | Q1–Q5 executed live (`Q4`: 1,250 incident reports; `Q5`: top 10 wildlife aggregation). |
| Mongo indexes + justification | DONE (verified live) | `mongo/01_seed_trip_reports.js`, `docs/mongodb_justification.md` | 3 custom indexes + `_id_` verified via `getIndexes()`. |
| Performance: 3 queries before EXPLAIN (ANALYZE, BUFFERS) | DONE (verified live) | `postgres/05a_perf_volume_and_before.sql`, `docs/performance_report.md` | Executed on 1.1M rows (`299.509 ms`, `392.255 ms`, `113.867 ms`); raw plans stored. |
| B-tree + GIN indexes + after measurements | DONE (verified live) | `postgres/05b_perf_after.sql`, `docs/performance_report.md` | Executed (`50.231 ms`, `10.061 ms`, `8.604 ms`); raw plans stored. |
| Before/after comparison + trade-off | DONE (verified live) | `docs/performance_report.md`, `docs/final_report.md` | Real measured numbers (`5.96x`, `38.99x`, `13.23x`) + `pg_size_pretty` sizes. |
| README with exact execution instructions | DONE (static) | `README.md` | Includes clean rebuild commands. |
| Clean rebuild from `docker compose down -v` then up | DONE (documented) / PARTIAL (lab-level) | `README.md` | Non-destructive DB rebuild (`01a`–`05b`) verified on `diving_club_verify`; `down -v` intentionally not run to preserve volumes. |
| ERD / relational schema deliverable | DONE (static) | `docs/ERD.md` | Mermaid ERD + 12-table summary. |
| Reproducible seed data (SQL + MongoDB) | DONE (verified live) | `postgres/02a_seed_A.sql`, `postgres/02b_seed_B.sql`, `mongo/01_seed_trip_reports.js` | Executed cleanly with `-v ON_ERROR_STOP=1` and `mongosh`. |
| Event table / equivalent slow-query demonstration | DONE (verified live) | `postgres/05a_perf_volume_and_before.sql`, `postgres/05b_perf_after.sql`, `docs/performance_report.md` | 1,100,015 rows in `dive_participant` & `payment`; Seq Scans >110ms before vs Index Scans after. |
| Demo instructions and screenshots deliverable | PARTIAL | `docs/live_demo_and_qa.md`, `docs/final_demo_checklist.md`, `README.md` | Instructions verified; **live terminal screenshots** still to be captured manually. |
| All group members able to explain contributions | PENDING (oral) | `docs/final_report.md` (contribution table), `docs/defense_preparation.md` | Contributions documented; oral defense rehearsal pending. |
| Report (8-15 pages) | PENDING (PDF export) | `docs/final_report.md` | Markdown complete and synced; manual PDF export + page count check pending. |
| Slides (10-15) | PENDING (PPTX/PDF export) | `docs/presentation_slides.md` | 13 slides in Markdown synced; manual PPTX + PDF export pending. |
| Oral defense + live demo readiness | DONE (smoke-tested) / PENDING (rehearsal) | `docs/live_demo_and_qa.md`, `docs/defense_preparation.md`, `docs/final_demo_checklist.md` | All demo commands verified live; team rehearsal pending. |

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
- [x] **DONE (verified live)** — Metrics, before/after table, and raw `EXPLAIN (ANALYZE, BUFFERS)` plans stored in `docs/performance_report.md`.
- [x] **DONE (verified live)** — Captured raw `EXPLAIN (ANALYZE, BUFFERS)` outputs in a live run on `diving_club_verify`.

---

## 4) Demo & defense readiness

- [x] **DONE** — Demo instructions documented (`docs/live_demo_and_qa.md`, README).
- [x] **DONE** — Final demo checklist prepared (`docs/final_demo_checklist.md`).
- [x] **DONE** — Defense Q&A preparation prepared (`docs/defense_preparation.md`).
- [x] **DONE (verified live)** — 2-session concurrency demo verified on `diving_club_verify`.
- [x] **DONE (verified live)** — RLS demo verified with `SET LOCAL ROLE` / `app.current_*`.
- [x] **DONE (verified live)** — Mongo Q1-Q5 verified on running Mongo container (`advdb-mongo`).
- [ ] **PENDING** — Team oral rehearsal and confirmation that both members can explain all parts.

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
- [x] **DONE (verified live)** - I4: `dive_trip` DB trigger enforces both `planned_max_depth <= dive_site.site_max_depth` (all trips) and `planned_max_depth <= certification_level.configured_max_depth` (training trips); `dive_site.site_max_depth` and `certification_level.configured_max_depth` update guards prevent lowering below existing trips; `02b_seed_B.sql` trips 6 & 7 updated to `25m` & `35m` (PASS).
- [x] **DONE (verified live)** - Execute prepared SQL/Mongo validation cases in `advdb-postgres` (`diving_club_verify`) and `advdb-mongo` (all B5, A1–A7, B1–B4, RLS, concurrency, and `05a`/`05b` regression checks PASS).

## 7) Final sign-off (before submission)

- [x] **DONE** — Report/slides synced with final code and live benchmark numbers.
- [ ] **PENDING** — Team confirms page/slide counts in final PDF/PPTX export formats.
- [x] **DONE (verified live)** — Live demo smoke test completed on `diving_club_verify` and `advdb-mongo`.
- [ ] **PENDING** — Final GitHub repo state reviewed and committed/pushed after teammate diff review.
- [ ] **PENDING** — Submission package uploaded/submitted per course instructions.
