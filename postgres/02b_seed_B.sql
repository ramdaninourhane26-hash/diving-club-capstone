-- ============================================================================
-- DIVING CLUB MANAGEMENT SYSTEM
-- Member B — Part 2: Seed Data (Tables 7 to 12)
-- File: postgres/02b_seed_B.sql
-- Execute AFTER 02a_seed_A.sql
-- ============================================================================

-- 7. DIVE SITES (6 sites — gps_point + features TEXT[])
INSERT INTO dive_site (site_id, name, coordinates, site_max_depth, difficulty, features) VALUES
(1, 'Baie de Collo',     ROW(37.005800, 6.565300)::gps_point, 18, 'easy',     ARRAY['reef', 'calm_water', 'sandy_bottom']),
(2, 'Récif de Stora',    ROW(36.901200, 6.882500)::gps_point, 25, 'moderate', ARRAY['reef', 'rock_wall', 'night_dive']),
(3, 'Grotte de Jijel',   ROW(36.821900, 5.766700)::gps_point, 35, 'advanced', ARRAY['cave', 'current', 'deep']),
(4, 'Épave d''El Kala',  ROW(36.895600, 8.443300)::gps_point, 42, 'advanced', ARRAY['wreck', 'deep', 'photography']),
(5, 'Cap Carbon Béjaïa', ROW(36.774700, 5.107200)::gps_point, 30, 'moderate', ARRAY['wall', 'arch', 'marine_life']),
(6, 'Crique de Tipaza',  ROW(36.594400, 2.447500)::gps_point, 12, 'easy',     ARRAY['reef', 'beginner_friendly', 'shallow']);

-- 8. DIVE TRIPS (10 trips — exploration <= 12m & training P1/P2/P3)
INSERT INTO dive_trip (trip_id, site_id, instructor_id, trip_date, trip_type, target_level_id, planned_max_depth, capacity, status) VALUES
-- Exploration trips (target_level_id IS NULL, planned_max_depth <= 12)
(1,  6, 1, '2026-06-10 09:00:00', 'exploration', NULL, 10, 8, 'completed'),
(2,  1, 2, '2026-06-15 09:30:00', 'exploration', NULL, 12, 6, 'completed'),
(3,  6, 1, '2026-07-05 10:00:00', 'exploration', NULL,  8, 6, 'open'),
(4,  1, 3, '2026-07-12 09:00:00', 'exploration', NULL, 12, 5, 'open'),

-- Training trips (target_level_id: 1=P1, 2=P2, 3=P3; planned_max_depth <= site_max_depth & level max)
(5,  1, 2, '2026-06-18 08:30:00', 'training', 1, 18, 6, 'completed'),
(6,  2, 3, '2026-06-22 08:30:00', 'training', 2, 25, 5, 'completed'),
(7,  3, 4, '2026-07-01 08:00:00', 'training', 3, 35, 4, 'open'),
(8,  5, 4, '2026-07-15 08:30:00', 'training', 2, 30, 6, 'open'),
(9,  4, 4, '2026-07-20 08:00:00', 'training', 3, 40, 4, 'planned'),

-- Concurrency test trip: capacity = 2, 1 confirmed -> 1 spot left!
(10, 6, 1, '2026-07-25 09:00:00', 'exploration', NULL, 10, 2, 'open');

-- 9. DIVE PARTICIPANTS (Bookings + Attendance + Tags)
INSERT INTO dive_participant (participant_id, trip_id, diver_id, booking_status, booked_at, role, buddy_diver_id, tags) VALUES
-- Trip 1 (completed exploration)
(1,  1,  9, 'attended',  '2026-06-01 10:00:00', 'tourist',         11,   ARRAY['bapteme', 'full_rental']),
(2,  1, 11, 'attended',  '2026-06-01 10:15:00', 'tourist',          9,   ARRAY['bapteme', 'photo']),
(3,  1, 13, 'no_show',   '2026-06-02 14:00:00', 'tourist',         NULL, ARRAY['full_rental']),

-- Trip 2 (completed exploration)
(4,  2, 15, 'attended',  '2026-06-05 11:00:00', 'tourist',          5,   ARRAY['photo', 'vip']),
(5,  2,  5, 'attended',  '2026-06-05 11:05:00', 'certified_diver', 15,   ARRAY['own_gear']),

-- Trip 3 (open exploration)
(6,  3, 17, 'confirmed', '2026-06-25 09:00:00', 'tourist',         NULL, ARRAY['full_rental']),
(7,  3, 19, 'confirmed', '2026-06-26 16:30:00', 'tourist',         NULL, ARRAY['bapteme', 'full_rental']),

-- Trip 5 (completed P1 training)
(8,  5, 10, 'attended',  '2026-06-10 09:00:00', 'student',         12,   ARRAY['p1_course', 'full_rental']),
(9,  5, 12, 'attended',  '2026-06-10 09:10:00', 'student',         10,   ARRAY['p1_course', 'full_rental']),

-- Trip 6 (completed P2 training — divers 1, 2, 4 have valid P1)
(10, 6,  1, 'attended',  '2026-06-12 12:00:00', 'student',          2,   ARRAY['p2_course', 'deep_prep']),
(11, 6,  2, 'attended',  '2026-06-12 12:20:00', 'student',          1,   ARRAY['p2_course', 'own_gear']),
(12, 6,  4, 'cancelled', '2026-06-13 15:00:00', 'student',         NULL, ARRAY['p2_course']),

-- Trip 7 (open P3 training — divers 3, 7 have valid P2)
(13, 7,  3, 'confirmed', '2026-06-20 10:00:00', 'student',          7,   ARRAY['p3_course', 'deep_prep']),
(14, 7,  7, 'confirmed', '2026-06-20 10:15:00', 'student',          3,   ARRAY['p3_course', 'own_gear', 'photo']),

-- Trip 10 (concurrency test: 1 of 2 spots taken)
(15, 10, 2, 'confirmed', '2026-07-01 08:00:00', 'tourist',         NULL, ARRAY['full_rental']);

-- 10. EQUIPMENT INVENTORY (20 items across all 5 types + edge cases)
INSERT INTO equipment (equipment_id, serial_number, equipment_type, condition, last_inspection_date, next_inspection_date) VALUES
(1,  'CYL-2026-001', 'cylinder',  'good', '2026-01-15', '2027-01-15'),
(2,  'CYL-2026-002', 'cylinder',  'good', '2026-01-15', '2027-01-15'),
(3,  'CYL-2026-003', 'cylinder',  'good', '2026-02-01', '2027-02-01'),
(4,  'CYL-2026-004', 'cylinder',  'good', '2026-02-01', '2027-02-01'),
(5,  'REG-2026-001', 'regulator', 'good', '2026-01-20', '2027-01-20'),
(6,  'REG-2026-002', 'regulator', 'good', '2026-01-20', '2027-01-20'),
(7,  'REG-2026-003', 'regulator', 'good', '2026-03-01', '2027-03-01'),
(8,  'BCD-2026-001', 'bcd',       'good', '2026-02-10', '2027-02-10'),
(9,  'BCD-2026-002', 'bcd',       'good', '2026-02-10', '2027-02-10'),
(10, 'BCD-2026-003', 'bcd',       'good', '2026-03-10', '2027-03-10'),
(11, 'WET-2026-001', 'wetsuit',   'good', '2026-01-05', '2027-01-05'),
(12, 'WET-2026-002', 'wetsuit',   'good', '2026-01-05', '2027-01-05'),
(13, 'WET-2026-003', 'wetsuit',   'good', '2026-04-01', '2027-04-01'),
(14, 'CMP-2026-001', 'computer',  'good', '2026-02-15', '2027-02-15'),
(15, 'CMP-2026-002', 'computer',  'good', '2026-02-15', '2027-02-15'),
(16, 'CMP-2026-003', 'computer',  'good', '2026-03-20', '2027-03-20'),
-- Edge cases for trigger testing
(17, 'CYL-2024-EXP', 'cylinder',  'good',        '2024-10-01', '2025-10-01'), -- Expired inspection
(18, 'REG-2025-MNT', 'regulator', 'maintenance', '2025-06-01', '2026-12-01'), -- Under maintenance
(19, 'BCD-2025-MNT', 'bcd',       'maintenance', '2025-07-01', '2026-12-01'), -- Under maintenance
(20, 'WET-2022-RET', 'wetsuit',   'retired',     '2022-01-01', '2023-01-01'); -- Retired

-- 11. EQUIPMENT LOANS (Returned, Damaged, and Active)
INSERT INTO equipment_loan (loan_id, equipment_id, participant_id, loan_date, return_date, status) VALUES
(1, 2,  1,  '2026-06-10 08:30:00', '2026-06-10 13:00:00', 'returned'),
(2, 5,  1,  '2026-06-10 08:30:00', '2026-06-10 13:00:00', 'returned'),
(3, 11, 2,  '2026-06-10 08:35:00', '2026-06-10 13:05:00', 'returned'),
(4, 8,  4,  '2026-06-15 09:00:00', '2026-06-15 13:30:00', 'damaged'),
-- Active loans (equipment 1, 6, 12 currently out)
(5, 1,  6,  '2026-07-05 08:30:00', NULL, 'active'),
(6, 6,  6,  '2026-07-05 08:30:00', NULL, 'active'),
(7, 12, 13, '2026-07-01 07:30:00', NULL, 'active');

-- 12. PAYMENTS (1:0..1 with dive_participant)
INSERT INTO payment (payment_id, participant_id, amount, payment_date, payment_method, payment_status) VALUES
(1,  1,  4500.00, '2026-06-01 10:05:00', 'cash',     'paid'),
(2,  2,  4500.00, '2026-06-01 10:20:00', 'card',     'paid'),
(3,  3,  4500.00, '2026-06-02 14:05:00', 'card',     'paid'),
(4,  4,  5000.00, '2026-06-05 11:02:00', 'transfer', 'paid'),
(5,  5,  3500.00, '2026-06-05 11:10:00', 'cash',     'paid'),
(6,  6,  4500.00, '2026-06-25 09:05:00', 'cash',     'pending'),
(7,  7,  4500.00, '2026-06-26 16:35:00', 'card',     'paid'),
(8,  8,  8000.00, '2026-06-10 09:05:00', 'transfer', 'paid'),
(9,  9,  8000.00, '2026-06-10 09:15:00', 'transfer', 'paid'),
(10, 10, 9500.00, '2026-06-12 12:05:00', 'card',     'paid'),
(11, 11, 9500.00, '2026-06-12 12:25:00', 'card',     'paid'),
(12, 12, 9500.00, '2026-06-13 15:05:00', 'card',     'refunded'),
(13, 13, 12000.00,'2026-06-20 10:05:00', 'transfer', 'paid'),
(14, 14, 12000.00,'2026-06-20 10:20:00', 'transfer', 'pending'),
(15, 15, 4500.00, '2026-07-01 08:05:00', 'cash',     'paid');

-- SYNC IDENTITY SEQUENCES (prevents PK collisions on future INSERTs)
SELECT setval(pg_get_serial_sequence('dive_site',        'site_id'),        (SELECT MAX(site_id)        FROM dive_site));
SELECT setval(pg_get_serial_sequence('dive_trip',        'trip_id'),        (SELECT MAX(trip_id)        FROM dive_trip));
SELECT setval(pg_get_serial_sequence('dive_participant', 'participant_id'), (SELECT MAX(participant_id) FROM dive_participant));
SELECT setval(pg_get_serial_sequence('equipment',        'equipment_id'),   (SELECT MAX(equipment_id)   FROM equipment));
SELECT setval(pg_get_serial_sequence('equipment_loan',   'loan_id'),        (SELECT MAX(loan_id)        FROM equipment_loan));
SELECT setval(pg_get_serial_sequence('payment',          'payment_id'),     (SELECT MAX(payment_id)     FROM payment));