# Diving Club Management System
## Polyglot Persistence Capstone — Advanced Databases (UEF11)

**Academic Year:** 2026/2027  
**Institution:** Université Constantine 2  
**Project Type:** Advanced Databases — Final Capstone  
**Team Size:** 2 Members

---

## 1. Project Overview

The Diving Club Management System is a database application designed to manage the activities of a diving club.

The system handles divers, instructors, certification levels, training courses, dive sites, dive trips, participants, equipment loans, and payments.

The project demonstrates **Polyglot Persistence** by combining PostgreSQL and MongoDB. Each database is used for the type of data and workload it handles best.

### Main Objectives

- Design a normalized PostgreSQL object-relational database.
- Implement business rules using PL/pgSQL functions, triggers, and procedures.
- Ensure transaction safety during concurrent dive-trip bookings.
- Apply database security using roles, privileges, and Row-Level Security.
- Use MongoDB for semi-structured diving trip reports.
- Improve PostgreSQL query performance through indexing and execution-plan analysis.

## 2. Technologies Used

| Technology | Purpose |
|---|---|
| PostgreSQL | Main relational and object-relational database |
| PL/pgSQL | Functions, triggers, and procedures |
| MongoDB | Semi-structured trip reports |
| SQL | Schema, queries, constraints, and indexes |
| JavaScript | MongoDB queries and aggregation |
| Docker | Database environment |
| Git / GitHub | Version control and collaboration |

## 3. System Architecture

The system uses two database engines:

### PostgreSQL — Main Database

PostgreSQL stores the structured and relational information:

- Divers and instructors
- Certification levels
- Training enrollments and tests
- Dive sites and dive trips
- Trip participants
- Equipment and equipment loans
- Payments

### MongoDB — Trip Reports

MongoDB stores semi-structured trip reports containing:

- Weather and sea conditions
- Visibility and water temperature
- Wildlife sightings
- Incident logs
- Trip debrief information

This separation allows PostgreSQL to manage structured relationships and integrity constraints, while MongoDB handles flexible nested documents.

## 4. Component A — PostgreSQL Object-Relational Core

The PostgreSQL database contains 12 tables.

### 4.1 Database Tables

| # | Table | Description |
|---|---|---|
| 1 | diver | Stores diver information |
| 2 | instructor | Stores instructor information |
| 3 | certification_level | Stores diving certification levels |
| 4 | diver_certification | Links divers to their certifications |
| 5 | training_enrollment | Stores training enrollments |
| 6 | training_test | Stores training test results |
| 7 | dive_site | Stores diving locations |
| 8 | dive_trip | Stores planned diving trips |
| 9 | dive_participant | Stores trip participants and booking information |
| 10 | equipment | Stores club equipment |
| 11 | equipment_loan | Manages equipment loans |
| 12 | payment | Stores booking payments |

### 4.2 Object-Relational Features

**Composite Type — `gps_point`**

A custom composite type represents geographic coordinates using latitude and longitude.

**Array / Collection**

Array columns are used to store multiple values, such as participant tags and dive-site features.

**Inheritance Design Decision**

PostgreSQL table inheritance was considered for the `diver` and `instructor` entities because both represent people involved in the diving club.

However, we decided not to use inheritance because PostgreSQL does not automatically propagate primary key, unique, and foreign key constraints to child tables in the same way as ordinary columns and CHECK constraints.

Using inheritance could complicate the enforcement of data integrity and relationships across the system.

Instead, we chose separate normalized tables for `diver` and `instructor`. This provides clearer relationships, independent constraints, and simpler maintenance.

Therefore, inheritance was evaluated and deliberately excluded because it does not provide sufficient advantages for this domain compared with the normalized relational design.

### 4.3 Business Rules

The database enforces important business rules:

- Training enrollment requires the appropriate prerequisite certification.
- Certification levels follow the progression P1 → P2 → P3.
- Training and tourist exploration activities are handled differently.
- Tourist exploration trips do not require a target certification level.
- Exploration depth is limited to 12 meters.
- Equipment loans are validated according to equipment condition, inspection date, and loan availability.
- Buddy-related participant constraints are validated.

### 4.4 PL/pgSQL Logic

The project includes functions, triggers, and a stored procedure.

| Database Object | Purpose |
|---|---|
| `check_training_prerequisite` | Checks certification prerequisites |
| `get_trip_stats` | Retrieves statistics for a dive trip |
| `fn_validate_equipment_loan` | Validates equipment loan conditions |
| `fn_validate_participant_buddy` | Validates participant buddy requirements |
| Training enrollment trigger | Prevents invalid training enrollment |
| Equipment loan trigger | Enforces equipment loan validation |
| Participant buddy trigger | Enforces buddy validation |
| `book_dive_trip` | Handles the booking operation |

### 4.5 Transaction Safety and Concurrency

The `book_dive_trip` procedure uses:

`SELECT ... FOR UPDATE`

This locks the selected dive-trip row while a booking transaction is in progress.

The procedure checks trip availability and capacity before inserting a participant and creating a pending payment.

This prevents concurrent transactions from booking more participants than the available capacity.

The concurrency scenario uses two independent PostgreSQL sessions attempting to book the final available place.

### 4.6 Views and Materialized Views

- `v_trip_participants`: displays trip participants and related information.
- `mv_monthly_trip_stats`: stores monthly trip statistics.

### 4.7 Security Model

The project defines three database roles:

- `club_admin`
- `club_instructor`
- `club_staff`

Row-Level Security is enabled and forced on `dive_participant`.

Instructors can access participants belonging to their own trips using the session variable:

`app.current_instructor_id`

Administrators and staff have broader access according to their assigned policies.

## 5. Component B — MongoDB NoSQL Database

### 5.1 Database and Collection

**Database:** `diving_club`  
**Collection:** `trip_reports`

The collection contains 10,000 semi-structured trip-report documents.

Each document can include nested information about sea conditions, wildlife sightings, and incident logs.

### 5.2 MongoDB Indexes

Three custom indexes are created:

1. `site.site_id_1`
2. `wildlife_sightings.species_1`
3. Compound index on:
   - `sea_conditions.visibility_m`
   - `sea_conditions.water_temperature_c`

MongoDB also maintains its default `_id_` index.

### 5.3 MongoDB Queries

Five meaningful queries are implemented:

| Query | Description |
|---|---|
| Q1 | Retrieves trip reports for a specific diving site, sorted by date |
| Q2 | Searches for a particular wildlife species |
| Q3 | Filters reports by visibility and water temperature |
| Q4 | Retrieves reports containing incident logs |
| Q5 | Aggregates wildlife sightings by site and species |

Q5 uses MongoDB aggregation stages such as `$unwind`, `$group`, `$sort`, and `$project`.

### 5.4 Why MongoDB?

Trip reports contain semi-structured and nested information. Different reports may include different weather details, wildlife observations, and incident information.

MongoDB is suitable because its document model naturally represents these nested structures.

Keeping all these reports in a strictly relational structure could require additional tables and joins, making flexible report retrieval and updates more complex.

The MongoDB design is documented in:

`docs/mongodb_justification.md`

## 6. Component C — Performance and Query Tuning

### 6.1 Benchmark Data

The performance study uses generated PostgreSQL data.

The benchmark script inserts:

- 10,000 benchmark divers
- 10 benchmark trips
- 100,000 benchmark participants

The purpose is to evaluate query execution on a larger dataset.

### 6.2 Indexing Strategy

The project uses different index types:

**B-tree indexes**

Used for structured filtering and lookup operations, including trip status, dates, and participant information.

**GIN indexes**

Used for array-based searches, including:

- `dive_participant.tags`
- `dive_site.features`

### 6.3 Measured Performance Results

The following results come from the recorded EXPLAIN ANALYZE executions.

| Query | Before Index | After Index | Improvement |
|---|---:|---:|---:|
| Booking status filter | 8.002 ms | 3.336 ms | 58.3% faster |
| Tags array search | 19.996 ms | 6.174 ms | 69.1% faster |

The execution plan for the tags query after indexing uses a GIN Bitmap Index Scan.

The booking-status query after indexing uses a Bitmap Index Scan on the composite participant index.

**Note:** These are the two directly comparable measurements currently documented. Additional before/after measurements should be included when the same third query has been measured in both configurations.

### 6.4 Index Trade-Off

Indexes improve query performance, but they also introduce costs:

- Additional disk storage.
- Extra maintenance during INSERT, UPDATE, and DELETE operations.
- More work for PostgreSQL when indexed values change.

Therefore, indexes should be selected according to actual query patterns rather than added without a purpose.

## 7. Entity Relationship Diagram

The database diagram is available in:

`docs/ERD.md`

It describes the 12 PostgreSQL tables and their relationships.

## 8. Project Structure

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
└── README.md
```

## 9. Installation and Execution

The project uses the standard course Docker database environment.

The following commands assume the PostgreSQL and MongoDB containers are already running with the names used in the course environment.

### 9.1 PostgreSQL

Connect to PostgreSQL:

```powershell
docker exec -it advdb-postgres psql -U student -d advdb
```

Execute the SQL scripts in this order from the project root:

```powershell
Get-Content .\postgres\01a_schema_A.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\01b_schema_B.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\02a_seed_A.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\02b_seed_B.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\03a_logic_A.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\03b_logic_B.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\04a_views_roles_A.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\04b_rls_concurrency_B.sql | docker exec -i advdb-postgres psql -U student -d advdb
```

### 9.2 Performance Scripts

Run the benchmark scripts after the schema, seed, and logic scripts:

```powershell
Get-Content .\postgres\05a_perf_before_A.sql | docker exec -i advdb-postgres psql -U student -d advdb

Get-Content .\postgres\05b_perf_after_B.sql | docker exec -i advdb-postgres psql -U student -d advdb
```

**Important:** `05a_perf_before_A.sql` inserts benchmark data. Run it only once on a fresh database. Do not execute it again on an already populated database unless the database has been intentionally reset.

### 9.3 MongoDB

Seed the MongoDB collection:

```powershell
Get-Content .\mongo\01_seed_trip_reports.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin diving_club'
```

Run Member A queries:

```powershell
Get-Content .\mongo\queries_A.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin diving_club'
```

Run Member B queries:

```powershell
Get-Content .\mongo\queries_B.js | docker exec -i advdb-mongo sh -c 'mongosh -u "$MONGO_INITDB_ROOT_USERNAME" -p "$MONGO_INITDB_ROOT_PASSWORD" --authenticationDatabase admin diving_club'
```

**Important:** The MongoDB seed script inserts 10,000 documents. Run it only once on a fresh collection unless you intentionally reset the database.

## 10. Team Contributions

The project was developed collaboratively by two members.

### Member A

- PostgreSQL schema — first six tables.
- PostgreSQL seed data — first six tables.
- Training prerequisite functions and trigger.
- Trip statistics function.
- Views and materialized view.
- Database roles and privileges.
- Performance benchmark before indexing.
- MongoDB queries Q1–Q3.
- Entity Relationship Diagram.

### Member B

- PostgreSQL schema — remaining six tables.
- PostgreSQL seed data — remaining six tables.
- Equipment loan and buddy validation logic.
- Transaction-safe booking procedure.
- Row-Level Security and concurrency scenario.
- Performance indexes and after-index analysis.
- MongoDB seed data.
- MongoDB queries Q4–Q5.
- MongoDB architecture justification.

Both members are responsible for understanding the complete system and its design decisions.

## 11. Conclusion

The Diving Club Management System demonstrates how multiple database technologies can work together in one application domain.

PostgreSQL provides a reliable relational and object-relational foundation with business rules, transaction safety, views, and access control.

MongoDB provides a flexible document model for semi-structured diving trip reports.

The performance study demonstrates how suitable indexes can improve query execution while introducing storage and write-maintenance trade-offs.

The project combines database modeling, programming, security, NoSQL design, concurrency control, and performance tuning in a single coherent system.

---

**Course:** Advanced Databases (UEF11)  
**Academic Year:** 2026/2027  
**Institution:** Université Constantine 2