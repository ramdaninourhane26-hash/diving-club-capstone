# Diving Club Management System
## Polyglot Database Capstone Project

A database management system designed to manage the activities of a diving club using a **polyglot database architecture** combining PostgreSQL and MongoDB.

The project demonstrates advanced database concepts, including object-relational modeling, PL/pgSQL programming, triggers, stored procedures, transaction management, security, indexing, performance evaluation, and NoSQL data management.

---

## 1. Project Objectives

The main objectives are to:

- Manage divers, instructors, certifications, and training enrollments.
- Organize diving trips and diving sites.
- Manage equipment loans and payments.
- Enforce business rules using database constraints and triggers.
- Implement secure access using PostgreSQL roles and Row-Level Security (RLS).
- Demonstrate transaction safety and concurrency control.
- Store flexible diving trip reports using MongoDB.
- Evaluate database performance before and after indexing.

---

## 2. Technologies Used

| Technology | Purpose |
|---|---|
| PostgreSQL | Main relational and object-relational database |
| MongoDB | Storage of flexible diving trip reports |
| PL/pgSQL | Functions, triggers, and stored procedures |
| Docker | Database environment |
| SQL | Schema creation, queries, and database management |
| JavaScript | MongoDB seed and query scripts |
| Mermaid | Entity Relationship Diagram (ERD) |

---

## 3. Database Architecture

The project follows a polyglot persistence approach:

- **PostgreSQL:** Stores structured and transactional data.
- **MongoDB:** Stores flexible trip reports, including environmental observations and incident information.

### PostgreSQL Tables

The relational database contains 12 main tables:

| # | Table | Description |
|---|---|---|
| 1 | diver | Stores club members and tourists |
| 2 | instructor | Stores diving instructors |
| 3 | certification_level | Defines diving certification levels |
| 4 | diver_certification | Links divers to their certifications |
| 5 | training_enrollment | Records training enrollments |
| 6 | training_test | Stores training test results |
| 7 | dive_site | Stores diving site information |
| 8 | dive_trip | Manages diving trips |
| 9 | dive_participant | Records trip participants |
| 10 | equipment | Manages club equipment |
| 11 | equipment_loan | Tracks equipment loans |
| 12 | payment | Records payments |

### Object-Relational Features

The project uses a PostgreSQL composite type:

- `gps_point`: Represents geographic coordinates using latitude and longitude.

The database also uses arrays and other PostgreSQL-specific features.

### Entity Relationship Diagram

The database structure and relationships between the 12 tables are documented in:

`docs/ERD.md`

The ERD is written using Mermaid and can be rendered directly on GitHub.

---

## 4. Main Database Features

### Functions and Triggers

- Training prerequisite validation.
- Automatic validation of training enrollment.
- Equipment loan validation.
- Buddy diver validation.
- Trip statistics calculation.

### Stored Procedure

`book_dive_trip(...)`

This procedure manages the booking process while checking trip availability, capacity, diver eligibility, and training requirements.

It uses transaction locking with `SELECT ... FOR UPDATE` to help prevent concurrent overbooking.

### Views and Materialized Views

- `v_trip_participants`: Displays diving trip participants.
- `mv_monthly_trip_stats`: Stores monthly trip statistics.

### Security

The project implements:

- PostgreSQL roles: `club_admin`, `club_instructor`, and `club_staff`.
- Role-based privileges using `GRANT`.
- Row-Level Security (RLS) on `dive_participant`.
- Policies controlling access to participant records.

### Business Rules

Examples include:

- Exploration trips must have a maximum planned depth of 12 meters.
- Exploration trips do not require a target certification level.
- Training trips require a target certification level.
- Equipment must satisfy loan validation rules.
- Training enrollment requires the appropriate prerequisite certification.

---

## 5. MongoDB Implementation

MongoDB is used to store flexible diving trip reports.

### Database and Collection

- Database: `diving_club`
- Collection: `trip_reports`

The seed script is:

`mongo/01_seed_trip_reports.js`

It generates 10,000 trip report documents.

### MongoDB Indexes

The implementation creates indexes on:

- `site.site_id`
- `wildlife_sightings.species`
- `sea_conditions.visibility_m` and `sea_conditions.water_temperature_c`

### MongoDB Queries

The project contains five queries divided between the two members.

**Member A — `mongo/queries_A.js`**

- Q1: Filtering trip reports by diving site.
- Q2: Searching for observed marine wildlife.
- Q3: Filtering reports by sea visibility and water temperature.

**Member B — `mongo/queries_B.js`**

- Q4: Retrieving reports containing incident logs.
- Q5: Aggregating observed species using `$unwind`, `$group`, and `$sort`.

### MongoDB Design Justification

The reasons for choosing MongoDB, its document structure, indexes, and implemented queries are explained in:

`docs/mongodb_justification.md`

---

## 6. Performance Evaluation

The project evaluates query performance before and after adding indexes.

### Indexing Strategies

The implementation includes:

- B-tree indexes for structured filtering.
- GIN indexes for array and feature searches.
- Composite indexes for frequently used filtering conditions.

### Benchmark Scripts

| File | Purpose |
|---|---|
| `05a_perf_before_A.sql` | Executes benchmark queries before additional indexes |
| `05b_perf_after_B.sql` | Creates indexes and evaluates query performance afterward |

The benchmark uses 100,000 participant records to evaluate query execution plans and execution time.

Performance is analyzed using:

`EXPLAIN (ANALYZE, BUFFERS)`

---

## 7. Project Structure

```text
diving-club-capstone/
│
├── postgres/
│   ├── 01a_schema_A.sql
│   ├── 01b_schema_B.sql
│   ├── 02a_seed_A.sql
│   ├── 02b_seed_B.sql
│   ├── 03a_logic_A.sql
│   ├── 03b_logic_B.sql
│   ├── 04a_views_roles_A.sql
│   ├── 04b_rls_concurrency_B.sql
│   ├── 05a_perf_before_A.sql
│   └── 05b_perf_after_B.sql
│
├── mongo/
│   ├── 01_seed_trip_reports.js
│   ├── queries_A.js
│   └── queries_B.js
│
├── docs/
│   ├── ERD.md
│   └── mongodb_justification.md
│
├── .gitignore
└── README.md
```

---

## 8. Installation and Execution

### Requirements

- Docker Desktop
- Running PostgreSQL container
- Running MongoDB container
- Git
- PowerShell

### PostgreSQL Setup

Connect to the PostgreSQL database:

```powershell
docker exec -it advdb-postgres psql -U student -d advdb
```

Run the SQL scripts from the project root in PowerShell, in the following order:

```powershell
Get-Content .\postgres\01a_schema_A.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\01b_schema_B.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\02a_seed_A.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\02b_seed_B.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\03a_logic_A.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\03b_logic_B.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\04a_views_roles_A.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\04b_rls_concurrency_B.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\05a_perf_before_A.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\05b_perf_after_B.sql | docker exec -i advdb-postgres psql -U student -d advdb
```

**Important:** The benchmark data insertion script should only be executed once on a fresh database because it inserts a large volume of benchmark records.

### MongoDB Setup

Run the MongoDB seed script from PowerShell:

```powershell
Get-Content .\mongo\01_seed_trip_reports.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin diving_club'
```

Run Member A's queries:

```powershell
Get-Content .\mongo\queries_A.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin diving_club'
```

Run Member B's queries:

```powershell
Get-Content .\mongo\queries_B.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin diving_club'
```

**Important:** The MongoDB seed script initializes the collection and its indexes. Run it only when setting up a fresh database or intentionally resetting the test data.

---

## 9. Team Contributions

The project is divided between two members.

### Member A

- PostgreSQL schema for the first six tables.
- Seed data for the first six tables.
- Training validation functions and triggers.
- Trip statistics function.
- Views and materialized views.
- PostgreSQL roles and privileges.
- Initial performance benchmark.
- MongoDB queries Q1–Q3.

### Member B

- PostgreSQL schema for the remaining six tables.
- Seed data for the remaining six tables.
- Equipment and buddy validation.
- Trip booking procedure and concurrency control.
- Row-Level Security policies.
- MongoDB seed data and queries Q4–Q5.
- Index creation and performance evaluation.

---

## 10. Conclusion

The Diving Club Management System demonstrates how relational and NoSQL databases can work together to support a real-world management application.

It combines PostgreSQL's consistency, transaction management, and advanced object-relational features with MongoDB's flexibility for storing semi-structured diving reports.

The project also highlights database security, business-rule enforcement, concurrency management, and performance optimization.

---

**Course:** Advanced Databases  
**Project:** Diving Club Management System — Polyglot Capstone