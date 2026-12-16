# Entity Relationship Diagram — Diving Club Management System

This document describes the 12 normalized (3NF) PostgreSQL tables in `diving_club`, defined in [01a_schema_A.sql](../postgres/01a_schema_A.sql) and [01b_schema_B.sql](../postgres/01b_schema_B.sql).

## 1. ER Diagram (Mermaid)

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

## 2. Table Summary & Object-Relational Highlights

| # | Table | Script | Key Constraints & Features |
|---|---|---|---|
| 1 | `diver` | `01a_schema_A.sql` | `UNIQUE(email)`, `CHECK(client_type IN ('tourist','member'))`, conditional `membership_date` |
| 2 | `instructor` | `01a_schema_A.sql` | `UNIQUE(email, qualification_ref)`, `CHECK(instructor_level IN ('M1','M2'))` |
| 3 | `certification_level` | `01a_schema_A.sql` | Self-FK `prerequisite_level_id`, `P1 -> P2 -> P3` max depth rules (`20, 30, 40`) |
| 4 | `diver_certification` | `01a_schema_A.sql` | `UNIQUE(diver_id, level_id, date_obtained)`, `UNIQUE(certificate_ref)` |
| 5 | `training_enrollment` | `01a_schema_A.sql` | Prerequisite check enforced via `before_training_enrollment_check` trigger |
| 6 | `training_test` | `01a_schema_A.sql` | `CHECK(score BETWEEN 0 AND 100)`, `CHECK(result IN ('passed','failed'))` |
| 7 | `dive_site` | `01b_schema_B.sql` | Composite type `gps_point`, `TEXT[]` array `features`, GPS bounds check |
| 8 | `dive_trip` | `01b_schema_B.sql` | `exploration` (depth <= 12m, no target level) vs `training` (target level required), `planned_max_depth <= site_max_depth` & `<= configured_max_depth` via triggers |
| 9 | `dive_participant` | `01b_schema_B.sql` | `UNIQUE(trip_id, diver_id)`, `TEXT[]` array `tags`, RLS enabled & forced |
| 10 | `equipment` | `01b_schema_B.sql` | `UNIQUE(serial_number)`, `next_inspection_date > last_inspection_date` |
| 11 | `equipment_loan` | `01b_schema_B.sql` | Partial unique index `uq_equipment_active_loan`, condition/inspection trigger |
| 12 | `payment` | `01b_schema_B.sql` | 1:0..1 `UNIQUE(participant_id)`, `CHECK(amount > 0)` |
