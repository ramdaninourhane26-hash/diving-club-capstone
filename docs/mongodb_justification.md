# MongoDB Justification — Diving Club Management System

## 1. Introduction

The Diving Club Management System uses a polyglot persistence architecture combining PostgreSQL and MongoDB.

PostgreSQL is the primary relational database used to manage structured and transactional information, while MongoDB stores diving trip reports containing semi-structured and variable information.

The purpose of using MongoDB is not to replace PostgreSQL, but to complement it by handling data that benefits from a flexible document-oriented model.

## 2. Why MongoDB Was Chosen

MongoDB was selected for the following reasons:

- **Flexible schema:** Trip reports may contain different observations depending on the diving activity.
- **Embedded documents:** Related information, such as site details, instructor information, sea conditions, weather observations, and wildlife sightings, can be stored together in one document.
- **Array support:** Wildlife sightings, incident logs, and participant summaries can contain multiple elements.
- **Document-oriented queries:** MongoDB provides convenient filtering, projection, sorting, and aggregation operations for trip reports.
- **Scalability:** The document model is suitable for storing a growing collection of diving reports.

## 3. Data Stored in MongoDB

The MongoDB database is named `diving_club`, and its main collection is `trip_reports`.

Each document represents one diving trip report and may contain:

| Field | Description |
|---|---|
| `report_id` | Unique report identifier |
| `trip_id` | Trip identifier used for report traceability (see cross-database ID strategy below) |
| `trip_date` | Date of the diving trip |
| `trip_type` | Type of diving activity |
| `site` | Embedded diving site information |
| `instructor` | Embedded instructor information |
| `participants_summary` | Summary of trip participants |
| `sea_conditions` | Visibility, water temperature, and current |
| `weather_observations` | Weather conditions |
| `wildlife_sightings` | Observed marine species |
| `incident_logs` | Recorded incidents |

**Cross-database ID strategy (explicit):**
- `site.site_id`, `instructor.instructor_id`, and `participants_summary.diver_id` are canonical identifiers taken from the PostgreSQL seed data (`dive_site` IDs 1–6, `instructor` IDs 1–5, `diver` IDs 1–20).
- The first 10 MongoDB reports reuse `trip_id` values `1–10` and map canonical trip metadata (site ID/name, instructor ID/name, trip date, trip type) from the 10 seeded PostgreSQL `dive_trip` rows. The remaining report content (participants, sea/weather observations, wildlife, debrief, incidents) remains synthetically generated for representative volume.
- The remaining 9,990 reports use synthetic historical `trip_id` values (`1000 + report_id`, i.e. `1011–11000` for reports 11–10000) to provide representative report volume. These synthetic IDs do **not** correspond to rows in the PostgreSQL `dive_trip` table and are not enforced by cross-database foreign keys.
- PostgreSQL remains the transactional source of truth for real trip records; MongoDB stores debriefing documents that reference the same domain identifiers for traceability and may include simulated historical trip reports. Identifier traceability is explicit; cross-database record-level consistency is not enforced.

The document structure allows each report to contain nested objects and arrays without requiring multiple relational joins to retrieve the complete report.

## 4. Access Patterns & Why This Data Fits MongoDB

### Primary Access Patterns on `trip_reports`

1. **Single-read site debriefing lookup:** Load full trip reports (site metadata, instructor summary, sea/weather conditions, participant depths, sightings, and incidents) filtered by `site.site_id` and sorted by `trip_date DESC` in one query (`Q1`).
2. **Array element search:** Find all reports where a specific marine species was observed inside `wildlife_sightings.species` (`Q2`) or filter reports that logged at least one safety incident in `incident_logs` (`Q4`).
3. **Environmental range queries:** Filter reports on nested sea-condition attributes (`visibility_m >= 15`, `water_temperature_c BETWEEN 20 AND 27`) (`Q3`).
4. **Analytical aggregation:** Unwind `wildlife_sightings` across 10,000 documents to compute per-site, per-species sighting totals and average depth (`Q5`).

### Why MongoDB Fits `trip_reports`

Diving trip reports are not limited to fixed attributes. Different trips produce variable numbers of wildlife observations, environmental measurements, and optional incident logs.

A document-oriented database is appropriate because:

1. **Aggregate boundary:** Each report groups all observations belonging to one diving trip into a single self-contained document.
2. **Embedded documents:** Nested objects (`site`, `instructor`, `sea_conditions`, `weather_observations`, `instructor_debriefing`) match how debriefing data is captured and read together.
3. **Native arrays & multikey indexes:** `wildlife_sightings`, `participants_summary`, and `incident_logs` are naturally represented as arrays and indexed directly via multikey indexes.
4. **Schema flexibility:** Optional incident details or new environmental sensors can be added per trip without altering a rigid table definition.

### What We Would Lose by Keeping `trip_reports` in PostgreSQL

Storing `trip_reports` purely in PostgreSQL would force an awkward trade-off:

- **Normalized relational tables (EAV / multi-table decomposition):** Splitting one report across 5+ child tables (`trip_report`, `report_weather`, `report_sea_conditions`, `report_sighting`, `report_incident`, `report_participant_depth`) would require multi-way `JOIN`s for every single report load, complicate writes, and trigger frequent `ALTER TABLE` migrations whenever field observations evolve.
- **Single `JSONB` column in PostgreSQL:** PostgreSQL `JSONB` can store nested JSON and supports querying, indexing, and aggregation. For this project's debrief/history access patterns, however, MongoDB's native document model is a more natural and ergonomic fit (embedded arrays/objects, array-level aggregation pipeline stages such as `$unwind`/`$group`/`$sort`, and straightforward multikey indexing over embedded arrays). Keeping these reports as JSONB blobs in PostgreSQL would also mix large semi-structured debrief documents into the transactional heap/WAL alongside ACID booking/payment workflows.

PostgreSQL remains responsible for the core relational entities and transactional rules (divers, instructors, certifications, training, trips, equipment, loans, and payments).

## 5. MongoDB Indexes

The project creates the following indexes to support frequently used queries:

| Index | Purpose |
|---|---|
| `{ "site.site_id": 1 }` | Filter reports by diving site |
| `{ "wildlife_sightings.species": 1 }` | Search reports by observed species |
| `{ "sea_conditions.visibility_m": 1, "sea_conditions.water_temperature_c": 1 }` | Filter reports by sea conditions |

These indexes correspond to the query requirements implemented in the project.

## 6. Implemented MongoDB Queries

The project demonstrates five MongoDB queries.

### Query 1 — Reports by Diving Site

Retrieves reports for a specific diving site using the embedded field `site.site_id`.

It also demonstrates:
- Field projection
- Sorting by trip date in descending order
- Limiting the number of returned documents

### Query 2 — Wildlife Species Search

Finds diving reports containing a specific marine species using the array field `wildlife_sightings.species`.

### Query 3 — Favorable Sea Conditions

Filters reports according to:
- Visibility greater than or equal to 15 meters
- Water temperature between 20°C and 27°C

This query demonstrates filtering on nested document fields using comparison operators.

### Query 4 — Reports with Incidents

Retrieves reports containing recorded incident information from the `incident_logs` array.

### Query 5 — Wildlife Aggregation

Uses the MongoDB aggregation pipeline to process wildlife observations.

The pipeline demonstrates:
- `$unwind` to process array elements individually
- `$group` to aggregate observations
- `$sort` to order the aggregation results

## 7. Test Data

The seed script `mongo/01_seed_trip_reports.js` generates 10,000 trip report documents.

The dataset is used to test the collection, indexes, and implemented queries with a larger volume of documents than the initial sample data.

## 8. MongoDB Query Execution Results

The five MongoDB queries were executed live against the `trip_reports` collection in `advdb-mongo` containing 10,000 documents (with reports 1–10 matching PostgreSQL `dive_trip` 1–10 metadata and reports 11–10000 using synthetic `trip_id` values `1011–11000`).

| Query | Description | Execution Result |
|---|---|---|
| Q1 | Reports by diving site | Successfully returned up to 5 sorted reports |
| Q2 | Wildlife species search | Successfully returned matching reports (up to 5 displayed) |
| Q3 | Favorable sea conditions | Successfully returned matching reports (up to 10 displayed) |
| Q4 | Reports with incidents | Returned 1,250 reports containing incident records |
| Q5 | Wildlife aggregation | Successfully generated grouped wildlife statistics, displaying the top 10 results |

The execution demonstrates MongoDB's support for filtering nested fields, querying arrays, sorting, projection, limiting, and aggregation.

The seed script also created three custom indexes to support the project's main query patterns.

*Note: The displayed limits refer to the number of results shown, not necessarily the total number of matching documents.*

## 9. PostgreSQL and MongoDB Responsibilities

| PostgreSQL | MongoDB |
|---|---|
| Core relational data | Diving trip reports |
| Primary and foreign keys | Embedded documents |
| Referential integrity | Flexible report structure |
| Transactions and concurrency | Document queries and aggregation |
| Training and certification rules | Wildlife and environmental observations |
| Equipment and payment management | Incident and trip observations |

The two databases serve complementary purposes within the same application.

## 10. Conclusion

Using PostgreSQL and MongoDB allows the Diving Club Management System to demonstrate a polyglot persistence architecture.

PostgreSQL handles structured relational data and transactional consistency, while MongoDB handles flexible, semi-structured diving reports.

This separation matches the characteristics of the project's data and demonstrates the use of both relational and NoSQL database technologies.
