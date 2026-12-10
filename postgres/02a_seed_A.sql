
-- =========================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Member A - Part 2: Seed Data
-- File: 02a_seed_A.sql
-- =========================================================

-- 1. DIVER: 20 divers
INSERT INTO diver (
    diver_id, full_name, email, phone,
    birth_date, client_type, membership_date, status
)
SELECT
    i,
    'Diver ' || i,
    'diver' || i || '@example.com',
    '055000' || LPAD(i::TEXT, 4, '0'),
    DATE '1995-01-01' + (i * 100),
    CASE WHEN i % 2 = 0 THEN 'member' ELSE 'tourist' END,
    CASE
        WHEN i % 2 = 0 THEN DATE '2025-01-01' + (i * 10)
        ELSE NULL
    END,
    'active'
FROM generate_series(1, 20) AS i;


-- 2. INSTRUCTOR: 5 instructors
INSERT INTO instructor (
    instructor_id, full_name, email,
    instructor_level, qualification_date,
    qualification_ref, status
)
VALUES
(1, 'Ahmed Benali', 'ahmed.instructor@example.com',
 'M1', '2020-03-15', 'QUAL-M1-001', 'active'),

(2, 'Sara Mansouri', 'sara.instructor@example.com',
 'M2', '2018-06-20', 'QUAL-M2-002', 'active'),

(3, 'Yacine Haddad', 'yacine.instructor@example.com',
 'M1', '2021-09-10', 'QUAL-M1-003', 'active'),

(4, 'Lina Boudiaf', 'lina.instructor@example.com',
 'M2', '2019-04-12', 'QUAL-M2-004', 'active'),

(5, 'Karim Saadi', 'karim.instructor@example.com',
 'M1', '2022-02-01', 'QUAL-M1-005', 'active');


-- 3. CERTIFICATION LEVELS
INSERT INTO certification_level (
    level_id, code, organization,
    configured_max_depth, prerequisite_level_id
)
VALUES
(1, 'P1', 'CMAS', 20, NULL),
(2, 'P2', 'CMAS', 30, 1),
(3, 'P3', 'CMAS', 40, 2);


-- 4. DIVER CERTIFICATIONS
-- Ordered so prerequisite levels exist before higher-level awards.
-- Added minimal prerequisite rows for divers 3, 5, and 7 to keep the seed
-- consistent with certification progression validation (P2 requires valid P1,
-- P3 requires valid P2).
INSERT INTO diver_certification (
    diver_cert_id, diver_id, level_id,
    date_obtained, expiration_date,
    status, certificate_ref
)
VALUES
(1, 1, 1, '2024-05-10', NULL, 'valid', 'CERT-001'),
(2, 2, 1, '2024-06-15', NULL, 'valid', 'CERT-002'),
(4, 4, 1, '2024-08-05', NULL, 'valid', 'CERT-004'),
(6, 6, 1, '2023-04-18', '2025-04-18', 'expired', 'CERT-006'),
(8, 8, 1, '2024-02-14', NULL, 'valid', 'CERT-008'),
(9, 3, 1, '2022-06-01', NULL, 'valid', 'CERT-009'),
(10, 5, 1, '2021-01-10', NULL, 'valid', 'CERT-010'),
(11, 5, 2, '2021-09-12', NULL, 'valid', 'CERT-011'),
(12, 7, 1, '2022-11-01', NULL, 'valid', 'CERT-012'),
(3, 3, 2, '2023-07-20', NULL, 'valid', 'CERT-003'),
(7, 7, 2, '2023-11-22', NULL, 'valid', 'CERT-007'),
(5, 5, 3, '2022-09-12', NULL, 'valid', 'CERT-005');


-- 5. TRAINING ENROLLMENTS
INSERT INTO training_enrollment (
    enrollment_id, diver_id, target_level_id,
    instructor_id, start_date, end_date, status
)
VALUES
(1, 1, 2, 1, '2026-09-01', NULL, 'ongoing'),
(2, 2, 2, 2, '2026-09-05', NULL, 'ongoing'),
(3, 4, 2, 3, '2026-08-01', '2026-09-01', 'passed'),
(4, 8, 2, 4, '2026-08-10', '2026-09-10', 'failed'),
(5, 3, 3, 5, '2026-09-15', NULL, 'ongoing');


-- 6. TRAINING TESTS
INSERT INTO training_test (
    test_id, enrollment_id, instructor_id,
    test_date, score, result
)
VALUES
(1, 3, 3, '2026-09-01', 85.00, 'passed'),
(2, 4, 4, '2026-09-10', 45.00, 'failed'),
(3, 1, 1, '2026-09-20', 70.00, 'passed');


-- =========================================================
-- END OF MEMBER A SEED DATA
-- =========================================================
