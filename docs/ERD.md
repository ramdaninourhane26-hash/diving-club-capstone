```mermaid
erDiagram
    DIVER {
        int diver_id PK
        varchar full_name
        varchar email
        varchar phone
        date birth_date
        varchar client_type
        date membership_date
        varchar status
    }

    INSTRUCTOR {
        int instructor_id PK
        varchar full_name
        varchar email
        varchar instructor_level
        date qualification_date
        varchar qualification_ref
        varchar status
    }

    CERTIFICATION_LEVEL {
        int level_id PK
        varchar code
        varchar organization
        int configured_max_depth
        int prerequisite_level_id FK
    }

    DIVER_CERTIFICATION {
        int diver_cert_id PK
        int diver_id FK
        int level_id FK
        date date_obtained
        date expiration_date
        varchar status
        varchar certificate_ref
    }

    TRAINING_ENROLLMENT {
        int enrollment_id PK
        int diver_id FK
        int target_level_id FK
        int instructor_id FK
        date start_date
        date end_date
        varchar status
    }

    TRAINING_TEST {
        int test_id PK
        int enrollment_id FK
        int instructor_id FK
        date test_date
        numeric score
        varchar result
    }

    DIVE_SITE {
        int site_id PK
        varchar name
        gps_point coordinates
        int site_max_depth
        varchar difficulty
        text_array features
    }

    DIVE_TRIP {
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

    DIVE_PARTICIPANT {
        int participant_id PK
        int trip_id FK
        int diver_id FK
        varchar booking_status
        timestamp booked_at
        varchar role
        int buddy_diver_id FK
        text_array tags
    }

    EQUIPMENT {
        int equipment_id PK
        varchar serial_number
        varchar equipment_type
        varchar condition
        date last_inspection_date
        date next_inspection_date
    }

    EQUIPMENT_LOAN {
        int loan_id PK
        int equipment_id FK
        int participant_id FK
        timestamp loan_date
        timestamp return_date
        varchar status
    }

    PAYMENT {
        int payment_id PK
        int participant_id FK
        numeric amount
        timestamp payment_date
        varchar payment_method
        varchar payment_status
    }

    DIVER ||--o{ DIVER_CERTIFICATION : obtains
    CERTIFICATION_LEVEL ||--o{ DIVER_CERTIFICATION : defines
    CERTIFICATION_LEVEL o|--o{ CERTIFICATION_LEVEL : prerequisite

    DIVER ||--o{ TRAINING_ENROLLMENT : enrolls
    CERTIFICATION_LEVEL ||--o{ TRAINING_ENROLLMENT : target_level
    INSTRUCTOR ||--o{ TRAINING_ENROLLMENT : supervises

    TRAINING_ENROLLMENT ||--o{ TRAINING_TEST : has
    INSTRUCTOR ||--o{ TRAINING_TEST : conducts

    DIVE_SITE ||--o{ DIVE_TRIP : hosts
    INSTRUCTOR ||--o{ DIVE_TRIP : leads
    CERTIFICATION_LEVEL o|--o{ DIVE_TRIP : target_level

    DIVE_TRIP ||--o{ DIVE_PARTICIPANT : includes
    DIVER ||--o{ DIVE_PARTICIPANT : participates
    DIVER o|--o{ DIVE_PARTICIPANT : buddy

    EQUIPMENT ||--o{ EQUIPMENT_LOAN : loaned_in
    DIVE_PARTICIPANT ||--o{ EQUIPMENT_LOAN : receives

    DIVE_PARTICIPANT ||--o| PAYMENT : has
```
