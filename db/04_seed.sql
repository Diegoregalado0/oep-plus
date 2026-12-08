-- Seed data.
-- Part 1 is the Checkpoint 2 database exactly as submitted (same ids, names,
-- emails and timestamps). Part 2 adds the Checkpoint 3 rows so the demo has
-- real volume: past trips with history, upcoming trips, a full trip with a
-- waitlist, and gear that came back damaged or lost.
-- The Checkpoint 2 trips are dated September to November 2026, and the end of
-- part 2 closes out the ones that have already run. Part 2 trips run from
-- fall 2025 to May 2027, so "today" (December 2026) has past and upcoming.
-- Rows load after 02_rules.sql, so every row here has passed the rule triggers.

PRAGMA foreign_keys = ON;
BEGIN;

-- =====================================================================
-- Part 1: Checkpoint 2 data
-- =====================================================================

INSERT INTO certifications (id, code, name, issuing_body, description, validity_months) VALUES
 (1, 'WFR', 'Wilderness First Responder', 'NOLS / SOLO', '80-hour backcountry medicine certification', 24),
 (2, 'WFA', 'Wilderness First Aid', 'NOLS', '16-hour front-country first aid', 24),
 (3, 'CPR', 'CPR / AED', 'American Red Cross', 'Basic life support', 24),
 (4, 'SWIFTWATER', 'Swiftwater Rescue Technician', 'ACA', 'Moving-water rescue for paddling trips', 36),
 (5, 'SPI', 'Single Pitch Instructor', 'AMGA', 'Top-rope and single-pitch climbing instruction', 36),
 (6, 'AVY1', 'Avalanche Level 1', 'AIARE', 'Winter travel in avalanche terrain', NULL);

INSERT INTO guides (id, first_name, last_name, email, phone, hired_on, active, created_at) VALUES
 (1, 'Maya', 'Ortiz', 'mortiz@ucmerced.edu', '209-555-0101', '2023-08-14', 1, '2026-11-11 21:52:19'),
 (2, 'Devon', 'Chen', 'dchen@ucmerced.edu', '209-555-0102', '2024-01-09', 1, '2026-11-11 21:52:19'),
 (3, 'Priya', 'Raman', 'praman@ucmerced.edu', '209-555-0103', '2024-09-03', 1, '2026-11-11 21:52:19'),
 (4, 'Sam', 'Whitfield', 'swhitfield@ucmerced.edu', '209-555-0104', '2025-08-25', 1, '2026-11-11 21:52:19'),
 (5, 'Jordan', 'Blake', 'jblake@ucmerced.edu', '209-555-0105', '2022-06-01', 1, '2026-11-11 21:52:19');

INSERT INTO guide_certifications (guide_id, certification_id, issued_on, expires_on, certificate_no) VALUES
 (1, 1, '2025-06-01', '2027-06-01', 'WFR-88201'),
 (1, 3, '2025-06-01', '2027-06-01', 'CPR-11904'),
 (1, 1, '2023-05-20', '2025-05-20', 'WFR-70118'),
 (2, 1, '2024-10-04', '2026-10-04', 'WFR-90233'),
 (2, 3, '2026-02-11', '2028-02-11', 'CPR-12877'),
 (3, 4, '2025-04-18', '2028-04-18', 'SWR-4410'),
 (3, 1, '2024-06-30', '2026-06-30', 'WFR-89044'),
 (3, 3, '2025-04-18', '2027-04-18', 'CPR-12011'),
 (4, 3, '2026-01-20', '2028-01-20', 'CPR-13320'),
 (4, 2, '2026-01-20', '2028-01-20', 'WFA-2298'),
 (5, 5, '2024-03-02', '2027-03-02', 'SPI-7781'),
 (5, 1, '2025-09-15', '2027-09-15', 'WFR-90881'),
 (5, 6, '2023-12-08', '2030-12-08', 'AVY-3310');

INSERT INTO members (id, first_name, last_name, email, phone, membership_type, membership_status, joined_on, created_at) VALUES
 (1, 'Alex', 'Nguyen', 'anguyen@ucmerced.edu', '209-555-0201', 'student', 'active', '2025-08-20', '2026-11-11 21:52:19'),
 (2, 'Bianca', 'Lopez', 'blopez@ucmerced.edu', '209-555-0202', 'student', 'active', '2025-08-21', '2026-11-11 21:52:19'),
 (3, 'Chris', 'Okafor', 'cokafor@ucmerced.edu', '209-555-0203', 'student', 'suspended', '2025-09-02', '2026-11-11 21:52:19'),
 (4, 'Dana', 'Kim', 'dkim@ucmerced.edu', '209-555-0204', 'student', 'active', '2025-09-04', '2026-11-11 21:52:19'),
 (5, 'Eli', 'Torres', 'etorres@ucmerced.edu', '209-555-0205', 'student', 'active', '2026-01-12', '2026-11-11 21:52:19'),
 (6, 'Farah', 'Haddad', 'fhaddad@ucmerced.edu', '209-555-0206', 'faculty', 'active', '2024-02-19', '2026-11-11 21:52:19'),
 (7, 'Gabe', 'Molina', 'gmolina@ucmerced.edu', '209-555-0207', 'staff', 'active', '2024-05-30', '2026-11-11 21:52:19'),
 (8, 'Hana', 'Sato', 'hsato@ucmerced.edu', '209-555-0208', 'student', 'active', '2026-01-15', '2026-11-11 21:52:19'),
 (9, 'Ivan', 'Petrov', 'ipetrov@ucmerced.edu', '209-555-0209', 'student', 'active', '2026-02-01', '2026-11-11 21:52:19'),
 (10, 'Kofi', 'Mensah', 'kmensah@ucmerced.edu', '209-555-0211', 'student', 'active', '2026-08-28', '2026-11-11 21:52:19'),
 (11, 'Jamie', 'Robinson', 'jrobinson@ucmerced.edu', '209-555-0210', 'student', 'active', '2026-09-01', '2026-11-11 21:52:19');

INSERT INTO equipment (id, name, category, total_quantity, condition, purchased_on, notes) VALUES
 (1, '4-Person Tent', 'shelter', 6, 'good', '2024-05-02', NULL),
 (2, '2-Person Tent', 'shelter', 8, 'good', '2023-04-18', NULL),
 (3, '65L Backpack', 'packs', 20, 'good', '2023-04-18', NULL),
 (4, 'Sleeping Bag 20F', 'sleep', 18, 'fair', '2022-09-30', 'oldest batch due for replacement'),
 (5, 'Bear Canister', 'storage', 10, 'good', '2024-05-02', NULL),
 (6, 'Whitewater Kayak', 'paddling', 8, 'good', '2025-03-11', NULL),
 (7, 'PFD Type V', 'paddling', 14, 'good', '2025-03-11', NULL),
 (8, 'Climbing Helmet', 'climbing', 12, 'good', '2024-08-15', NULL),
 (9, 'Top-Rope Kit', 'climbing', 3, 'good', '2024-08-15', 'rope, quickdraws, anchor material'),
 (10, 'Satellite Messenger', 'safety', 2, 'good', '2025-01-20', 'one per group, mandatory backcountry'),
 (11, 'Group First Aid Kit', 'safety', 4, 'good', '2025-01-20', NULL),
 (12, 'Trekking Poles (pair)', 'packs', 10, 'poor', '2021-10-05', 'frequently bent');

INSERT INTO trips (id, name, destination, description, difficulty, start_date, end_date, capacity, fee_cents, required_certification_id, pre_trip_meeting_at, meeting_processed_at, status, created_at) VALUES
 (1, 'Explore Yosemite in the Winter', 'Yosemite NP', NULL, 'moderate', '2026-03-14', '2026-03-16', 10, 8500, 1, '2026-03-10 18:00:00', '2026-03-10 18:00:00', 'completed', '2026-11-11 21:52:19'),
 (2, 'Explore Santa Cruz', 'Santa Cruz', NULL, 'easy', '2026-04-11', '2026-04-11', 12, 3000, NULL, NULL, NULL, 'completed', '2026-11-11 21:52:19'),
 (3, 'Hike Gaylor Lakes', 'Tuolumne Meadows', NULL, 'strenuous', '2026-05-02', '2026-05-04', 8, 11000, 1, '2026-04-28 18:00:00', '2026-04-28 18:00:00', 'completed', '2026-11-11 21:52:19'),
 (4, 'Whale Watching Kayak Tour', 'Monterey Bay', NULL, 'easy', '2026-09-19', '2026-09-19', 2, 4000, 4, '2026-09-10 18:00:00', NULL, 'open', '2026-11-11 21:52:19'),
 (5, 'Hike Dewey Point', 'Yosemite NP', NULL, 'strenuous', '2026-10-10', '2026-10-10', 3, 4500, 1, '2026-10-06 18:00:00', NULL, 'open', '2026-11-11 21:52:19'),
 (6, 'Camp Yosemite Valley', 'Yosemite Valley', NULL, 'moderate', '2026-10-17', '2026-10-18', 8, 6000, 1, '2026-10-13 18:00:00', NULL, 'open', '2026-11-11 21:52:19'),
 (7, 'Intro to Backpacking', 'Merced River', NULL, 'moderate', '2026-10-18', '2026-10-19', 6, 2500, 1, NULL, NULL, 'open', '2026-11-11 21:52:19'),
 (8, 'Indoor Rock Climbing | Alpine', 'Alpine, Modesto', NULL, 'moderate', '2026-10-24', '2026-10-25', 6, 7500, 5, '2026-10-20 18:00:00', NULL, 'open', '2026-11-11 21:52:19'),
 (9, 'Joshua Tree Stargazing', 'Joshua Tree NP', NULL, 'strenuous', '2026-11-06', '2026-11-09', 10, 13500, 1, '2026-11-02 18:00:00', NULL, 'open', '2026-11-11 21:52:19'),
 (10, 'Hike Lembert Dome and Dog Lake', 'Tuolumne Meadows', NULL, 'moderate', '2027-01-16', '2027-01-17', 8, 9000, 6, '2027-01-12 18:00:00', NULL, 'draft', '2026-11-11 21:52:19');

INSERT INTO trip_guides (trip_id, guide_id, role, assigned_at) VALUES
 (1, 1, 'lead', '2026-11-11 21:52:19'),
 (2, 4, 'lead', '2026-11-11 21:52:19'),
 (2, 2, 'assistant', '2026-11-11 21:52:19'),
 (3, 5, 'lead', '2026-11-11 21:52:19'),
 (4, 3, 'lead', '2026-11-11 21:52:19'),
 (5, 1, 'lead', '2026-11-11 21:52:19'),
 (6, 5, 'lead', '2026-11-11 21:52:19'),
 (7, 1, 'lead', '2026-11-11 21:52:19'),
 (8, 5, 'lead', '2026-11-11 21:52:19'),
 (9, 1, 'lead', '2026-11-11 21:52:19'),
 (9, 5, 'assistant', '2026-11-11 21:52:19');

INSERT INTO trip_equipment (id, trip_id, equipment_id, quantity, checked_out_at, checked_in_at, return_condition, notes) VALUES
 (1, 1, 2, 5, '2026-03-13 09:00:00', '2026-03-17 16:00:00', 'good', NULL),
 (2, 1, 3, 10, '2026-03-13 09:00:00', '2026-03-17 16:00:00', 'fair', NULL),
 (3, 1, 12, 6, '2026-03-13 09:00:00', '2026-03-17 16:00:00', 'damaged', 'two pairs bent beyond repair'),
 (4, 1, 10, 1, '2026-03-13 09:00:00', '2026-03-17 16:00:00', 'good', NULL),
 (5, 2, 11, 2, '2026-04-10 12:00:00', '2026-04-12 10:00:00', 'good', NULL),
 (6, 2, 12, 4, '2026-04-10 12:00:00', '2026-04-12 10:00:00', 'damaged', 'one pair snapped'),
 (7, 3, 1, 3, '2026-05-01 08:00:00', '2026-05-05 17:00:00', 'good', NULL),
 (8, 3, 4, 8, '2026-05-01 08:00:00', '2026-05-05 17:00:00', 'fair', NULL),
 (9, 3, 10, 1, '2026-05-01 08:00:00', '2026-05-05 17:00:00', 'lost', 'dropped in a creek crossing'),
 (10, 3, 12, 5, '2026-05-01 08:00:00', '2026-05-05 17:00:00', 'good', NULL),
 (11, 4, 6, 2, NULL, NULL, NULL, NULL),
 (12, 4, 7, 3, NULL, NULL, NULL, NULL),
 (13, 5, 11, 1, NULL, NULL, NULL, NULL),
 (14, 6, 1, 4, NULL, NULL, NULL, NULL),
 (15, 6, 4, 8, NULL, NULL, NULL, NULL),
 (16, 8, 8, 6, NULL, NULL, NULL, NULL),
 (17, 8, 9, 2, NULL, NULL, NULL, NULL),
 (18, 9, 1, 3, NULL, NULL, NULL, NULL),
 (19, 9, 5, 8, NULL, NULL, NULL, NULL),
 (20, 9, 10, 1, NULL, NULL, NULL, NULL);

INSERT INTO registrations (id, trip_id, member_id, status, registered_at, confirmed_at, cancelled_at, cancel_reason, payment_status, amount_paid_cents, attended_pre_trip_meeting) VALUES
 (1, 1, 1, 'completed', '2026-02-10 09:12:00', '2026-02-10 09:12:00', NULL, NULL, 'paid', 8500, 1),
 (2, 1, 2, 'completed', '2026-02-10 09:40:00', '2026-02-10 09:40:00', NULL, NULL, 'paid', 8500, 1),
 (3, 1, 6, 'completed', '2026-02-11 14:05:00', '2026-02-11 14:05:00', NULL, NULL, 'paid', 8500, 1),
 (4, 1, 4, 'completed', '2026-02-12 08:00:00', '2026-02-12 08:00:00', NULL, NULL, 'paid', 8500, 1),
 (5, 1, 3, 'no_show', '2026-02-13 17:22:00', '2026-02-13 17:22:00', '2026-02-13 17:22:00', NULL, 'paid', 8500, 0),
 (6, 2, 1, 'completed', '2026-03-20 10:00:00', '2026-03-20 10:00:00', NULL, NULL, 'paid', 3000, 1),
 (7, 2, 4, 'completed', '2026-03-20 10:03:00', '2026-03-20 10:03:00', NULL, NULL, 'paid', 3000, 1),
 (8, 2, 5, 'completed', '2026-03-21 19:44:00', '2026-03-21 19:44:00', NULL, NULL, 'paid', 3000, 1),
 (9, 2, 7, 'completed', '2026-03-22 11:15:00', '2026-03-22 11:15:00', NULL, NULL, 'waived', 0, 1),
 (10, 2, 8, 'cancelled', '2026-03-23 09:00:00', '2026-03-23 09:00:00', '2026-03-23 09:00:00', NULL, 'refunded', 3000, 0),
 (11, 3, 2, 'completed', '2026-04-05 12:30:00', '2026-04-05 12:30:00', NULL, NULL, 'paid', 11000, 1),
 (12, 3, 6, 'completed', '2026-04-05 12:45:00', '2026-04-05 12:45:00', NULL, NULL, 'paid', 11000, 1),
 (13, 3, 9, 'completed', '2026-04-06 08:20:00', '2026-04-06 08:20:00', NULL, NULL, 'paid', 11000, 1),
 (14, 4, 1, 'confirmed', '2026-08-30 09:00:00', '2026-08-30 09:00:00', NULL, NULL, 'paid', 4000, 1),
 (15, 4, 2, 'confirmed', '2026-08-30 09:05:00', '2026-08-30 09:05:00', NULL, NULL, 'paid', 4000, 0),
 (16, 4, 4, 'waitlisted', '2026-08-31 16:40:00', NULL, NULL, NULL, 'paid', 4000, 0),
 (17, 5, 5, 'confirmed', '2026-09-01 07:00:00', '2026-09-01 07:00:00', NULL, NULL, 'paid', 4500, 0),
 (18, 5, 6, 'confirmed', '2026-09-01 07:02:00', '2026-09-01 07:02:00', NULL, NULL, 'paid', 4500, 0),
 (19, 5, 7, 'confirmed', '2026-09-01 07:09:00', '2026-09-01 07:09:00', NULL, NULL, 'paid', 4500, 0),
 (20, 5, 8, 'waitlisted', '2026-09-01 07:15:00', NULL, NULL, NULL, 'paid', 4500, 0),
 (21, 5, 9, 'waitlisted', '2026-09-02 21:30:00', NULL, NULL, NULL, 'paid', 4500, 0),
 (22, 6, 1, 'confirmed', '2026-09-03 10:00:00', '2026-09-03 10:00:00', NULL, NULL, 'paid', 6000, 0),
 (23, 6, 10, 'confirmed', '2026-09-04 13:00:00', '2026-09-04 13:00:00', NULL, NULL, 'paid', 6000, 0),
 (24, 8, 4, 'confirmed', '2026-09-05 08:30:00', '2026-09-05 08:30:00', NULL, NULL, 'paid', 7500, 0),
 (25, 9, 2, 'confirmed', '2026-09-06 19:00:00', '2026-09-06 19:00:00', NULL, NULL, 'paid', 13500, 0),
 (26, 9, 6, 'confirmed', '2026-09-07 09:15:00', '2026-09-07 09:15:00', NULL, NULL, 'paid', 13500, 0),
 (27, 7, 10, 'confirmed', '2026-09-08 11:00:00', '2026-09-08 11:00:00', NULL, NULL, 'paid', 2500, 0);

-- =====================================================================
-- Part 2: Checkpoint 3 additions
-- =====================================================================

-- ---------------------------------------------------------- catalog additions
INSERT INTO certifications (id, code, name, issuing_body, description, validity_months) VALUES
 (7, 'LNT', 'Leave No Trace Trainer', 'Leave No Trace Center', 'Two-day outdoor ethics trainer course', NULL);

-- -------------------------------------------------------------------- guides
INSERT INTO guides (id, first_name, last_name, email, phone, hired_on) VALUES
 (6,  'Luis',   'Ramirez',  'lramirez@ucmerced.edu',  '209-555-0106', '2025-01-13'),
 (7,  'Tessa',  'Morgan',   'tmorgan@ucmerced.edu',   '209-555-0107', '2023-03-01'),
 (8,  'Marcus', 'Lee',      'mlee@ucmerced.edu',      '209-555-0108', '2024-08-19'),
 (9,  'Aisha',  'Bello',    'abello@ucmerced.edu',    '209-555-0109', '2025-02-03'),
 (10, 'Ryan',   'Castillo', 'rcastillo@ucmerced.edu', '209-555-0110', '2026-09-08');

INSERT INTO guide_certifications (guide_id, certification_id, issued_on, expires_on, certificate_no) VALUES
 -- Luis: front-country only (WFA + CPR), no WFR
 (6,  2, '2025-11-06', '2027-11-06', 'WFA-2141'),
 (6,  3, '2025-11-06', '2027-11-06', 'CPR-12655'),
 -- Tessa: WFR current, swiftwater lapsed in May so she is off the paddling trips
 (7,  1, '2025-12-01', '2027-12-01', 'WFR-91502'),
 (7,  4, '2023-05-30', '2026-05-30', 'SWR-3982'),
 (7,  3, '2025-12-01', '2027-12-01', 'CPR-13011'),
 -- Marcus: winter lead, WFR + avalanche
 (8,  1, '2026-01-10', '2028-01-10', 'WFR-91877'),
 (8,  6, '2025-12-14', '2032-12-14', 'AVY-3567'),
 (8,  3, '2026-01-10', '2028-01-10', 'CPR-13290'),
 -- Aisha: climbing instructor, WFR runs out at the end of December
 (9,  5, '2025-03-20', '2028-03-20', 'SPI-7930'),
 (9,  1, '2024-12-30', '2026-12-30', 'WFR-90412'),
 (9,  3, '2025-03-20', '2027-03-20', 'CPR-12340'),
 -- Ryan: new trainee
 (10, 3, '2026-08-25', '2028-08-25', 'CPR-13702'),
 (10, 7, '2026-06-15', '2031-06-15', 'LNT-0533');

-- ------------------------------------------------------------------- members
INSERT INTO members (id, first_name, last_name, email, phone, membership_type, membership_status, joined_on) VALUES
 (12, 'Maria',     'Gonzalez',  'mgonzalez@ucmerced.edu',   '209-555-0212', 'student',   'active',    '2025-08-25'),
 (13, 'Ethan',     'Park',      'epark@ucmerced.edu',       '209-555-0213', 'student',   'active',    '2025-08-26'),
 (14, 'Sofia',     'Hernandez', 'shernandez@ucmerced.edu',  '209-555-0214', 'student',   'active',    '2025-09-03'),
 (15, 'Noah',      'Williams',  'nwilliams@ucmerced.edu',   '209-555-0215', 'student',   'active',    '2025-09-10'),
 (16, 'Isabella',  'Cruz',      'icruz@ucmerced.edu',       '209-555-0216', 'student',   'active',    '2025-09-15'),
 (17, 'Liam',      'Patel',     'lpatel@ucmerced.edu',      '209-555-0217', 'student',   'active',    '2025-10-02'),
 (18, 'Ava',       'Martinez',  'amartinez@ucmerced.edu',   '209-555-0218', 'student',   'active',    '2025-10-06'),
 (19, 'Mateo',     'Rivera',    'mrivera@ucmerced.edu',     '209-555-0219', 'student',   'active',    '2026-01-20'),
 (20, 'Chloe',     'Tran',      'ctran@ucmerced.edu',       '209-555-0220', 'student',   'active',    '2026-01-22'),
 (21, 'Daniel',    'Okoye',     'dokoye@ucmerced.edu',      '209-555-0221', 'student',   'active',    '2026-01-27'),
 (22, 'Emily',     'Sanchez',   'esanchez@ucmerced.edu',    '209-555-0222', 'student',   'active',    '2026-02-03'),
 (23, 'Jacob',     'Huang',     'jhuang@ucmerced.edu',      '209-555-0223', 'student',   'active',    '2026-02-09'),
 (24, 'Olivia',    'Reyes',     'oreyes@ucmerced.edu',      '209-555-0224', 'student',   'active',    '2026-02-17'),
 (25, 'Andrew',    'Kowalski',  'akowalski@ucmerced.edu',   '209-555-0225', 'faculty',   'active',    '2024-09-12'),
 (26, 'Grace',     'Liu',       'gliu@ucmerced.edu',        '209-555-0226', 'faculty',   'active',    '2025-01-30'),
 (27, 'Robert',    'Alvarez',   'ralvarez@ucmerced.edu',    '209-555-0227', 'staff',     'active',    '2023-11-06'),
 (28, 'Megan',     'Foster',    'mfoster@ucmerced.edu',     '209-555-0228', 'staff',     'active',    '2025-03-14'),
 (29, 'Tyler',     'Brooks',    'tbrooks.cats@gmail.com',   '209-555-0229', 'alumni',    'active',    '2024-06-01'),
 (30, 'Natalie',   'Vega',      'nvega.alum@gmail.com',     '209-555-0230', 'alumni',    'active',    '2025-05-20'),
 (31, 'Paul',      'Henderson', 'phenderson@sbcglobal.net', '209-555-0231', 'community', 'active',    '2025-07-08'),
 (32, 'Leah',      'Kaplan',    'leah.kaplan@outlook.com',  '209-555-0232', 'community', 'active',    '2026-03-01'),
 (33, 'Adrian',    'Morales',   'amorales@ucmerced.edu',    '209-555-0233', 'student',   'active',    '2026-08-24'),
 (34, 'Priyanka',  'Shah',      'pshah@ucmerced.edu',       '209-555-0234', 'student',   'active',    '2026-08-25'),
 (35, 'Kevin',     'Duong',     'kduong@ucmerced.edu',      '209-555-0235', 'student',   'active',    '2026-08-27'),
 (36, 'Samantha',  'Ortega',    'sortega@ucmerced.edu',     '209-555-0236', 'student',   'active',    '2026-08-29'),
 (37, 'Marcus',    'Johnson',   'mjohnson@ucmerced.edu',    '209-555-0237', 'student',   'active',    '2026-09-02'),
 (38, 'Lily',      'Chen',      'lchen@ucmerced.edu',       '209-555-0238', 'student',   'active',    '2026-09-03'),
 (39, 'Omar',      'Farouk',    'ofarouk@ucmerced.edu',     '209-555-0239', 'student',   'active',    '2026-09-05'),
 (40, 'Zoe',       'Anderson',  'zanderson@ucmerced.edu',   '209-555-0240', 'student',   'active',    '2026-09-09'),
 -- Ben no-showed the snow camping trip and still owes for lost poles
 (41, 'Ben',       'Carter',    'bcarter@ucmerced.edu',     '209-555-0241', 'student',   'suspended', '2025-02-11'),
 -- Rachel graduated and did not renew
 (42, 'Rachel',    'Kim',       'rkim@ucmerced.edu',        '209-555-0242', 'student',   'expired',   '2024-09-01');

-- ---------------------------------------------------------------- equipment
INSERT INTO equipment (id, name, category, total_quantity, condition, purchased_on, notes) VALUES
 (13, 'Snowshoes (pair)',       'winter',   12, 'good',    '2025-11-20', NULL),
 (14, 'Avalanche Beacon',       'safety',    6, 'new',     '2026-11-02', 'bought for the winter season'),
 (15, 'Camp Stove',             'cooking',   8, 'good',    '2024-05-02', NULL),
 (16, 'Water Filter',           'cooking',   6, 'fair',    '2023-04-18', 'two cartridges need replacing'),
 (17, 'Headlamp',               'misc',     25, 'good',    '2025-08-15', NULL),
 (18, 'Dome Tent (2014 batch)', 'shelter',   4, 'retired', '2014-09-01', 'poles cracked, kept for parts'),
 (19, 'Sit-on-top Kayak',       'paddling', 10, 'good',    '2025-03-11', NULL);

-- -------------------------------------------------------------------- trips
-- 11-17 are past (one cancelled), 18-25 are coming up.
INSERT INTO trips (id, name, destination, description, difficulty, start_date, end_date, capacity,
                   fee_cents, required_certification_id, pre_trip_meeting_at, meeting_processed_at, status) VALUES
 (11, 'Lake Yosemite Sunset Paddle',     'Lake Yosemite, Merced',  'Welcome-week paddle on the lake behind campus', 'easy',      '2025-09-27', '2025-09-27', 12, 1500,  4,    NULL,                  NULL,                  'completed'),
 (12, 'Pinnacles Cave Hike',             'Pinnacles NP',           'Bear Gulch and Balconies caves, bring a headlamp', 'moderate', '2025-10-18', '2025-10-18', 10, 2500,  1,    '2025-10-14 18:00:00', '2025-10-14 18:00:00', 'completed'),
 (13, 'Big Sur Coast Backpacking',       'Big Sur',                'Two nights on the Pine Ridge Trail',          'strenuous', '2025-11-07', '2025-11-09',  8, 9500,  1,    '2025-11-03 18:00:00', '2025-11-03 18:00:00', 'completed'),
 (14, 'Snow Camping at Badger Pass',     'Yosemite NP',            'Intro to winter camping and snow shelters',   'strenuous', '2026-01-24', '2026-01-25',  8, 10500, 6,    '2026-01-20 18:00:00', '2026-01-20 18:00:00', 'completed'),
 (15, 'Mt. Diablo Day Hike',             'Mount Diablo SP',        'Cancelled: storm closed the summit road',      'moderate',  '2026-02-21', '2026-02-21', 14, 2000,  NULL, NULL,                  NULL,                  'cancelled'),
 (16, 'American River Rafting',          'Coloma',                 'Class III South Fork run with a licensed outfitter', 'moderate', '2026-06-06', '2026-06-06', 10, 9500, 4, '2026-06-02 18:00:00', '2026-06-02 18:00:00', 'completed'),
 (17, 'Mono Lake South Tufa Walk',       'Lee Vining',             'Tufa towers at sunrise, camp at Lundy',       'easy',      '2026-08-22', '2026-08-23', 12, 6500,  1,    '2026-08-18 18:00:00', '2026-08-18 18:00:00', 'completed'),
 (18, 'Point Reyes Coastal Backpacking', 'Point Reyes NS',         'Coast Camp overnight, elephant seal season',  'moderate',  '2026-12-12', '2026-12-13',  6, 5500,  1,    '2026-12-03 18:00:00', NULL,                  'open'),
 (19, 'Snowshoe Badger Pass',            'Yosemite NP',            'Snowshoe to Dewey Point and camp out',        'moderate',  '2027-01-23', '2027-01-24',  8, 5500,  6,    '2027-01-19 18:00:00', NULL,                  'open'),
 (20, 'Henry Cowell Redwoods Overnight', 'Felton',                 'Easy overnight under the redwoods',           'easy',      '2027-01-23', '2027-01-24', 10, 4500,  2,    NULL,                  NULL,                  'open'),
 (21, 'Lake Yosemite Kayak Clinic',      'Lake Yosemite, Merced',  'Strokes, rescues and wet exits',              'easy',      '2027-02-06', '2027-02-06', 12, 2000,  4,    NULL,                  NULL,                  'open'),
 (22, 'Pinnacles Rock Climbing',         'Pinnacles NP',           'Top-rope weekend for first-time climbers',    'moderate',  '2027-02-20', '2027-02-21',  8, 8500,  5,    '2027-02-16 18:00:00', NULL,                  'open'),
 (23, 'Death Valley Spring Break Backpacking', 'Death Valley NP',  'Six days in Cottonwood and Marble canyons',   'strenuous', '2027-03-20', '2027-03-25', 10, 16500, 1,    '2027-03-15 18:00:00', NULL,                  'open'),
 (24, 'Yosemite Wildflower Hike',        'Hite Cove, Yosemite',    'Spring wildflowers along the Merced River',   'easy',      '2027-04-17', '2027-04-17', 15, 3000,  NULL, NULL,                  NULL,                  'open'),
 (25, 'Kings Canyon Backpacking',        'Kings Canyon NP',        'Three days to Mist Falls and Paradise Valley', 'strenuous', '2027-05-14', '2027-05-16',  8, 12000, 1,    '2027-05-10 18:00:00', NULL,                  'open');

-- ------------------------------------------------------- guide assignments
-- Every row here passes rule 3; see 05_rule_demo.sql for ones that do not.
INSERT INTO trip_guides (trip_id, guide_id, role) VALUES
 (11, 3, 'lead'), (11, 7, 'assistant'),
 (12, 1, 'lead'),
 (13, 5, 'lead'), (13, 9, 'assistant'),
 (14, 5, 'lead'), (14, 8, 'assistant'),
 (15, 6, 'lead'),
 (16, 3, 'lead'),
 (17, 7, 'lead'), (17, 8, 'assistant'),
 (18, 1, 'lead'), (18, 8, 'assistant'),
 (19, 5, 'lead'), (19, 8, 'assistant'),
 (20, 4, 'lead'), (20, 6, 'assistant'),
 (21, 3, 'lead'),
 (22, 5, 'lead'), (22, 9, 'assistant'),
 (23, 1, 'lead'), (23, 7, 'assistant'),
 (24, 10, 'lead'), (24, 6, 'assistant'),
 (25, 8, 'lead');

-- ----------------------------------------------------- equipment checkouts
-- Past trips: gear went out and came back, some of it damaged or lost.
INSERT INTO trip_equipment (trip_id, equipment_id, quantity, checked_out_at, checked_in_at, return_condition, notes) VALUES
 (11, 19, 6,  '2025-09-27 15:00:00', '2025-09-27 20:30:00', 'damaged', 'hull cracked on the boat ramp'),
 (11, 7,  12, '2025-09-27 15:00:00', '2025-09-27 20:30:00', 'good',    NULL),
 (12, 17, 10, '2025-10-17 16:00:00', '2025-10-19 10:00:00', 'good',    NULL),
 (12, 11, 1,  '2025-10-17 16:00:00', '2025-10-19 10:00:00', 'good',    NULL),
 (13, 2,  4,  '2025-11-06 15:00:00', '2025-11-10 12:00:00', 'good',    NULL),
 (13, 3,  8,  '2025-11-06 15:00:00', '2025-11-10 12:00:00', 'fair',    NULL),
 (13, 5,  8,  '2025-11-06 15:00:00', '2025-11-10 12:00:00', 'good',    NULL),
 (13, 16, 2,  '2025-11-06 15:00:00', '2025-11-10 12:00:00', 'damaged', 'housing cracked, filter clogged'),
 (13, 10, 1,  '2025-11-06 15:00:00', '2025-11-10 12:00:00', 'good',    NULL),
 (14, 1,  2,  '2026-01-23 15:00:00', '2026-01-26 11:00:00', 'good',    NULL),
 (14, 4,  8,  '2026-01-23 15:00:00', '2026-01-26 11:00:00', 'fair',    NULL),
 (14, 13, 8,  '2026-01-23 15:00:00', '2026-01-26 11:00:00', 'damaged', 'two binding straps torn'),
 (14, 12, 6,  '2026-01-23 15:00:00', '2026-01-26 11:00:00', 'lost',    'left at the trailhead'),
 (16, 7,  10, '2026-06-05 16:00:00', '2026-06-07 09:00:00', 'fair',    NULL),
 (16, 11, 1,  '2026-06-05 16:00:00', '2026-06-07 09:00:00', 'good',    NULL),
 (17, 3,  6,  '2026-08-21 15:00:00', '2026-08-24 10:00:00', 'good',    NULL),
 (17, 15, 3,  '2026-08-21 15:00:00', '2026-08-24 10:00:00', 'good',    NULL),
 (17, 17, 2,  '2026-08-21 15:00:00', '2026-08-24 10:00:00', 'lost',    'lost at camp'),
 -- Coming up: reserved, not issued yet. These go through rule 4.
 (18, 2,  3,  NULL, NULL, NULL, NULL),
 (18, 5,  6,  NULL, NULL, NULL, NULL),
 (18, 10, 1,  NULL, NULL, NULL, NULL),
 (18, 15, 2,  NULL, NULL, NULL, NULL),
 (19, 13, 8,  NULL, NULL, NULL, NULL),
 (19, 1,  4,  NULL, NULL, NULL, NULL),
 (19, 14, 4,  NULL, NULL, NULL, NULL),
 (19, 10, 1,  NULL, NULL, NULL, NULL),
 (19, 4,  8,  NULL, NULL, NULL, NULL),
 (20, 2,  4,  NULL, NULL, NULL, NULL),
 (20, 15, 3,  NULL, NULL, NULL, NULL),
 (21, 19, 8,  NULL, NULL, NULL, NULL),
 (21, 7,  10, NULL, NULL, NULL, NULL),
 (22, 9,  3,  NULL, NULL, NULL, 'all three kits'),
 (22, 8,  8,  NULL, NULL, NULL, NULL),
 (23, 3,  10, NULL, NULL, NULL, NULL),
 (23, 16, 4,  NULL, NULL, NULL, NULL),
 (23, 10, 2,  NULL, NULL, NULL, 'both messengers, groups split on day 3'),
 (23, 11, 2,  NULL, NULL, NULL, NULL),
 (25, 5,  8,  NULL, NULL, NULL, NULL),
 (25, 3,  8,  NULL, NULL, NULL, NULL),
 (25, 2,  4,  NULL, NULL, NULL, NULL);

-- ------------------------------------------------------------ registrations
-- Past trips. The fee and confirmed_at are filled in by reg_after_insert.
INSERT INTO registrations (trip_id, member_id, status, registered_at, attended_pre_trip_meeting) VALUES
 (11, 12, 'completed', '2025-09-02 10:15:00', 1),
 (11, 13, 'completed', '2025-09-02 10:20:00', 1),
 (11, 14, 'completed', '2025-09-04 09:00:00', 1),
 (11, 1,  'completed', '2025-09-05 12:30:00', 1),
 (11, 2,  'completed', '2025-09-05 12:41:00', 1),
 (11, 6,  'completed', '2025-09-08 08:05:00', 1),
 (11, 15, 'completed', '2025-09-11 19:22:00', 1),
 (11, 16, 'completed', '2025-09-16 14:00:00', 1),
 (11, 7,  'completed', '2025-09-18 11:11:00', 1),
 (11, 4,  'completed', '2025-09-20 16:45:00', 1),
 (12, 12, 'completed', '2025-10-03 09:00:00', 1),
 (12, 14, 'completed', '2025-10-03 09:04:00', 1),
 (12, 17, 'completed', '2025-10-03 13:30:00', 1),
 (12, 25, 'completed', '2025-10-04 08:15:00', 1),
 (12, 27, 'completed', '2025-10-05 10:00:00', 1),
 (12, 1,  'completed', '2025-10-06 18:20:00', 1),
 (12, 18, 'completed', '2025-10-07 07:50:00', 1),
 (12, 29, 'completed', '2025-10-08 21:10:00', 1),
 (12, 4,  'completed', '2025-10-09 12:00:00', 1),
 (13, 13, 'completed', '2025-10-12 09:00:00', 1),
 (13, 15, 'completed', '2025-10-12 09:02:00', 1),
 (13, 16, 'completed', '2025-10-12 09:05:00', 1),
 (13, 17, 'completed', '2025-10-12 09:30:00', 1),
 (13, 26, 'completed', '2025-10-13 12:00:00', 1),
 (13, 28, 'completed', '2025-10-14 15:45:00', 1),
 (13, 30, 'completed', '2025-10-15 20:00:00', 1),
 (13, 2,  'completed', '2025-10-16 08:30:00', 1),
 (14, 12, 'completed', '2026-01-05 10:00:00', 1),
 (14, 18, 'completed', '2026-01-05 10:06:00', 1),
 (14, 25, 'completed', '2026-01-06 09:00:00', 1),
 (14, 27, 'completed', '2026-01-06 14:20:00', 1),
 (14, 6,  'completed', '2026-01-07 11:00:00', 1),
 (14, 19, 'completed', '2026-01-20 13:00:00', 1),
 (14, 20, 'completed', '2026-01-22 16:00:00', 1),
 (16, 19, 'completed', '2026-05-04 09:00:00', 1),
 (16, 20, 'completed', '2026-05-04 09:03:00', 1),
 (16, 21, 'completed', '2026-05-04 09:10:00', 1),
 (16, 22, 'completed', '2026-05-05 12:00:00', 1),
 (16, 23, 'completed', '2026-05-05 12:30:00', 1),
 (16, 24, 'completed', '2026-05-06 17:40:00', 1),
 (16, 32, 'completed', '2026-05-07 08:00:00', 1),
 (16, 26, 'completed', '2026-05-08 10:10:00', 1),
 (16, 8,  'completed', '2026-05-10 19:30:00', 1),
 (17, 1,  'completed', '2026-07-20 10:00:00', 1),
 (17, 4,  'completed', '2026-07-20 10:05:00', 1),
 (17, 6,  'completed', '2026-07-21 09:00:00', 1),
 (17, 12, 'completed', '2026-07-22 14:00:00', 1),
 (17, 16, 'completed', '2026-07-23 11:30:00', 1),
 (17, 20, 'completed', '2026-07-24 08:45:00', 1),
 (17, 25, 'completed', '2026-07-25 13:15:00', 1),
 (17, 30, 'completed', '2026-07-28 18:00:00', 1),
 (17, 31, 'completed', '2026-08-01 09:20:00', 1),
 (17, 42, 'completed', '2026-08-03 16:00:00', 1);

-- Past no-shows and cancellations.
INSERT INTO registrations (trip_id, member_id, status, registered_at, cancelled_at, cancel_reason,
                           payment_status, amount_paid_cents) VALUES
 (12, 31, 'no_show',   '2025-10-10 09:00:00', '2025-10-14 18:00:00', 'missed mandatory pre-trip meeting', 'paid',     2500),
 (12, 13, 'cancelled', '2025-10-04 11:00:00', '2025-10-12 08:00:00', 'midterm conflict',                  'refunded', 2500),
 (14, 41, 'no_show',   '2026-01-08 22:00:00', '2026-01-20 18:00:00', 'missed mandatory pre-trip meeting', 'paid',     10500),
 (15, 21, 'cancelled', '2026-02-01 10:00:00', '2026-02-18 10:00:00', 'trip cancelled',                    'refunded', 2000),
 (15, 22, 'cancelled', '2026-02-04 12:00:00', '2026-02-18 10:00:00', 'trip cancelled',                    'refunded', 2000),
 (15, 23, 'cancelled', '2026-02-10 09:30:00', '2026-02-18 10:00:00', 'trip cancelled',                    'refunded', 2000),
 (15, 24, 'cancelled', '2026-02-17 15:00:00', '2026-02-18 10:00:00', 'trip cancelled',                    'refunded', 2000),
 (15, 14, 'cancelled', '2026-02-02 08:00:00', '2026-02-18 10:00:00', 'trip cancelled',                    'refunded', 2000),
 (15, 15, 'cancelled', '2026-02-02 08:10:00', '2026-02-18 10:00:00', 'trip cancelled',                    'refunded', 2000),
 (16, 28, 'cancelled', '2026-05-06 09:00:00', '2026-05-20 12:00:00', 'injury',                            'refunded', 9500);

-- Upcoming trips, in the order people signed up. Rows must reach the
-- capacity trigger in that order: the ones past capacity are waitlisted by
-- the database, not marked here.
INSERT INTO registrations (trip_id, member_id, registered_at, attended_pre_trip_meeting) VALUES
 -- Point Reyes (capacity 6, meeting was Dec 3): Kevin and Samantha did not go
 (18, 33, '2026-11-02 09:00:00', 1),
 (18, 34, '2026-11-02 09:01:00', 1),
 (18, 35, '2026-11-02 09:05:00', 0),
 (18, 12, '2026-11-03 12:00:00', 1),
 (18, 36, '2026-11-04 18:30:00', 0),
 (18, 37, '2026-11-05 10:00:00', 1),
 (18, 38, '2026-11-09 08:00:00', 0),
 (18, 39, '2026-11-12 21:15:00', 0),
 -- Snowshoe Badger Pass (capacity 8): sold out in a day, three waiting
 (19, 19, '2026-11-16 08:00:00', 0),
 (19, 20, '2026-11-16 08:00:30', 0),
 (19, 25, '2026-11-16 08:02:00', 0),
 (19, 27, '2026-11-16 08:03:00', 0),
 (19, 13, '2026-11-16 08:10:00', 0),
 (19, 14, '2026-11-16 08:12:00', 0),
 (19, 40, '2026-11-16 09:40:00', 0),
 (19, 22, '2026-11-16 11:00:00', 0),
 (19, 23, '2026-11-16 13:20:00', 0),
 (19, 24, '2026-11-17 07:45:00', 0),
 (19, 15, '2026-11-18 19:00:00', 0),
 (20, 16, '2026-11-20 10:00:00', 0),
 (20, 17, '2026-11-20 10:30:00', 0),
 (20, 18, '2026-11-21 09:00:00', 0),
 (20, 29, '2026-11-22 15:00:00', 0),
 (20, 32, '2026-11-24 12:00:00', 0),
 (20, 30, '2026-11-30 17:00:00', 0),
 (21, 33, '2026-11-25 09:00:00', 0),
 (21, 34, '2026-11-25 09:10:00', 0),
 (21, 21, '2026-11-26 14:00:00', 0),
 (21, 26, '2026-11-28 10:00:00', 0),
 (21, 28, '2026-12-01 08:30:00', 0),
 (21, 11, '2026-12-02 16:00:00', 0),
 (22, 17, '2026-11-30 11:00:00', 0),
 (22, 23, '2026-12-01 10:00:00', 0),
 (22, 37, '2026-12-02 12:00:00', 0),
 (22, 40, '2026-12-03 09:30:00', 0),
 (23, 12, '2026-11-10 08:00:00', 0),
 (23, 13, '2026-11-10 08:05:00', 0),
 (23, 25, '2026-11-11 10:00:00', 0),
 (23, 26, '2026-11-12 12:00:00', 0),
 (23, 30, '2026-11-15 18:00:00', 0),
 (23, 31, '2026-11-19 09:00:00', 0),
 (23, 15, '2026-11-22 20:00:00', 0),
 (24, 6,  '2026-12-01 09:00:00', 0),
 (24, 7,  '2026-12-01 09:30:00', 0),
 (24, 8,  '2026-12-02 11:00:00', 0),
 (24, 9,  '2026-12-03 13:00:00', 0),
 (24, 1,  '2026-12-04 10:00:00', 0),
 (25, 5,  '2026-12-04 12:00:00', 0),
 (25, 19, '2026-12-05 09:00:00', 0),
 (25, 36, '2026-12-06 15:00:00', 0);

-- Robert is OEP staff and comes on the winter trip as a volunteer, so no fee.
UPDATE registrations SET payment_status = 'waived', amount_paid_cents = 0
 WHERE trip_id = 19 AND member_id = 27;


-- The Checkpoint 2 trips 4-9 ran between September and November 2026 but were
-- still marked open. Close them out so the data matches today: the trip and
-- its confirmed seats are completed, and anyone still on a waitlist never got
-- a seat, so their registration is cancelled and refunded.
UPDATE registrations
   SET status = 'cancelled',
       cancelled_at = (SELECT start_date || ' 00:00:00' FROM trips WHERE id = registrations.trip_id),
       cancel_reason = 'trip ran without a seat opening up',
       payment_status = 'refunded'
 WHERE trip_id BETWEEN 4 AND 9 AND status = 'waitlisted';

UPDATE registrations SET status = 'completed'
 WHERE trip_id BETWEEN 4 AND 9 AND status = 'confirmed';

UPDATE trips SET status = 'completed' WHERE id BETWEEN 4 AND 9 AND status = 'open';

COMMIT;
