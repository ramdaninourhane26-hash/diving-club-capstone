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
| `trip_id` | Related PostgreSQL trip identifier |
| `trip_date` | Date of the diving trip |
| `trip_type` | Type of diving activity |
| `site` | Embedded diving site information |
| `instructor` | Embedded instructor information |
| `participants_summary` | Summary of trip participants |
| `sea_conditions` | Visibility, water temperature, and current |
| `weather_observations` | Weather conditions |
| `wildlife_sightings` | Observed marine species |
| `incident_logs` | Recorded incidents |

The document structure allows each report to contain nested objects and arrays without requiring multiple relational joins to retrieve the complete report.

## 4. Why This Data Is Suitable for MongoDB

Diving trip reports are not limited to fixed attributes. Different trips may produce different numbers of wildlife observations, weather details, or incident records.

A document-oriented database is appropriate because:

1. Each report groups information belonging to one diving trip.
2. Nested fields represent information naturally associated with the report.
3. Arrays allow multiple sightings and incidents.
4. Optional observations can be represented without requiring every document to have exactly the same structure.

PostgreSQL remains responsible for the core relational entities and transactional rules, such as divers, instructors, certifications, training, trips, equipment, loans, and payments.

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

The five MongoDB queries were executed successfully against the `trip_reports` collection containing 10,000 documents.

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