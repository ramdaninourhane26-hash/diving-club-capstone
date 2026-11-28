
-- =========================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Member A - Part 1: Core Schema
-- File: 01a_schema_A.sql
-- =========================================================

-- 1. DIVER
CREATE TABLE diver (
    diver_id INTEGER PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(150) UNIQUE NOT NULL,
    phone VARCHAR(20) NOT NULL,
    birth_date DATE NOT NULL,
    client_type VARCHAR(10) NOT NULL
        CHECK (client_type IN ('tourist', 'member')),
    membership_date DATE,
    status VARCHAR(15) NOT NULL
        CHECK (status IN ('active', 'inactive', 'suspended')),

    CONSTRAINT chk_diver_membership_date
        CHECK (
            (client_type = 'member' AND membership_date IS NOT NULL)
            OR
            (client_type = 'tourist' AND membership_date IS NULL)
        )
);


-- 2. INSTRUCTOR
CREATE TABLE instructor (
    instructor_id INTEGER PRIMARY KEY,
    full_name VARCHAR(100) NOT NULL,
    email VARCHAR(150) UNIQUE NOT NULL,
    instructor_level VARCHAR(2) NOT NULL
        CHECK (instructor_level IN ('M1', 'M2')),
    qualification_date DATE NOT NULL,
    qualification_ref VARCHAR(100) UNIQUE NOT NULL,
    status VARCHAR(10) NOT NULL
        CHECK (status IN ('active', 'inactive'))
);


-- 3. CERTIFICATION LEVEL
CREATE TABLE certification_level (
    level_id INTEGER PRIMARY KEY,
    code VARCHAR(2) UNIQUE NOT NULL
        CHECK (code IN ('P1', 'P2', 'P3')),
    organization VARCHAR(20) DEFAULT 'CMAS',
    configured_max_depth INTEGER NOT NULL
        CHECK (configured_max_depth IN (20, 30, 40)),
    prerequisite_level_id INTEGER,

    CONSTRAINT fk_level_prerequisite
        FOREIGN KEY (prerequisite_level_id)
        REFERENCES certification_level(level_id),

    CONSTRAINT chk_level_prerequisite
        CHECK (
            (code = 'P1' AND prerequisite_level_id IS NULL)
            OR
            (code IN ('P2', 'P3') AND prerequisite_level_id IS NOT NULL)
        )
);


-- 4. DIVER CERTIFICATION
CREATE TABLE diver_certification (
    diver_cert_id INTEGER PRIMARY KEY,
    diver_id INTEGER NOT NULL,
    level_id INTEGER NOT NULL,
    date_obtained DATE NOT NULL,
    expiration_date DATE,
    status VARCHAR(10) NOT NULL
        CHECK (status IN ('valid', 'expired', 'revoked')),
    certificate_ref VARCHAR(100) UNIQUE NOT NULL,

    CONSTRAINT fk_certification_diver
        FOREIGN KEY (diver_id)
        REFERENCES diver(diver_id),

    CONSTRAINT fk_certification_level
        FOREIGN KEY (level_id)
        REFERENCES certification_level(level_id),

    CONSTRAINT chk_certification_dates
        CHECK (
            expiration_date IS NULL
            OR expiration_date >= date_obtained
        ),

    CONSTRAINT uq_diver_level_date
        UNIQUE (diver_id, level_id, date_obtained)
);


-- 5. TRAINING ENROLLMENT
CREATE TABLE training_enrollment (
    enrollment_id INTEGER PRIMARY KEY,
    diver_id INTEGER NOT NULL,
    target_level_id INTEGER NOT NULL,
    instructor_id INTEGER NOT NULL,
    start_date DATE NOT NULL,
    end_date DATE,
    status VARCHAR(15) NOT NULL
        CHECK (status IN ('ongoing', 'passed', 'failed', 'cancelled')),

    CONSTRAINT fk_enrollment_diver
        FOREIGN KEY (diver_id)
        REFERENCES diver(diver_id),

    CONSTRAINT fk_enrollment_target_level
        FOREIGN KEY (target_level_id)
        REFERENCES certification_level(level_id),

    CONSTRAINT fk_enrollment_instructor
        FOREIGN KEY (instructor_id)
        REFERENCES instructor(instructor_id),

    CONSTRAINT chk_enrollment_dates
        CHECK (
            end_date IS NULL
            OR end_date >= start_date
        )
);


-- 6. TRAINING TEST
CREATE TABLE training_test (
    test_id INTEGER PRIMARY KEY,
    enrollment_id INTEGER NOT NULL,
    instructor_id INTEGER NOT NULL,
    test_date DATE NOT NULL,
    score NUMERIC(5,2) NOT NULL
        CHECK (score >= 0 AND score <= 100),
    result VARCHAR(10) NOT NULL
        CHECK (result IN ('passed', 'failed')),

    CONSTRAINT fk_test_enrollment
        FOREIGN KEY (enrollment_id)
        REFERENCES training_enrollment(enrollment_id),

    CONSTRAINT fk_test_instructor
        FOREIGN KEY (instructor_id)
        REFERENCES instructor(instructor_id)
);

-- =========================================================
-- END OF MEMBER A SCHEMA
-- =========================================================
