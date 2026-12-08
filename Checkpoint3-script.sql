-- ============================================================================
-- CSE 111 Fall 2026: Project Checkpoint 3 Script
-- Project Title: OEP+: UC Merced Outdoor Experience Program
-- Team Members: Cameron Nguyen, Diego Regalado
-- File: Checkpoint3-script.sql
-- ============================================================================

-- ============================================================================
-- CHANGES SINCE CHECKPOINT 2
-- ============================================================================
-- 1. Business rules: the five rules from the project brief, which lived in
--    PL/pgSQL functions in Checkpoint 1, are back as SQLite triggers
--    (RAISE(ABORT, ...) in BEFORE triggers for checks, AFTER triggers for
--    waitlisting and promotion). The no-show sweep (rule 5) is time-driven,
--    so the application runs it as one transaction and the promotion trigger
--    refills the seats.
-- 2. Views: the 8 reporting views were ported to SQLite (FILTER aggregates,
--    window functions, date() arithmetic instead of Postgres date math).
-- 3. Data: every Checkpoint 2 row is kept as is. Added 1 certification type,
--    5 guides, 31 members, 7 equipment items, 15 trips, 25 guide assignments,
--    40 equipment checkouts and 113 registrations, so the demo has past trips,
--    upcoming trips, full trips with waitlists, and damaged or lost gear.
-- 4. Checkpoint 2 trips 4-9, dated September to November 2026, are closed
--    out as completed (their waitlisted registrations cancelled and
--    refunded) so the data is consistent with today, December 2026.
-- 5. No table changes. The schema is the Checkpoint 2 schema.
--
-- Running this file against the Checkpoint 2 database produces the
-- Checkpoint 3 database (oep.sqlite3).
-- ============================================================================

-- ============================================================================
-- MEMBER CONTRIBUTIONS SUMMARY
-- ============================================================================
-- Every part of this script: Diego Regalado: 50%, Cameron Nguyen: 50%
-- ============================================================================

PRAGMA foreign_keys = ON;

-- ============================================================================
-- PART 1: BUSINESS RULE TRIGGERS (db/02_rules.sql)
-- ============================================================================

-- Business-rule enforcement (brief section 5), as SQLite triggers.
-- The rules hold for every client of the database file, not just the API:
-- the sqlite3 shell gets the same refusals the web console does.
--
-- SQLite triggers cannot change NEW or call stored functions, so:
--   * a check is "SELECT RAISE(ABORT, msg) WHERE <rule is broken>" in a
--     BEFORE trigger, which cancels the statement with that message;
--   * anything that has to change the row (waitlisting, the fee, timestamps)
--     is an AFTER trigger that UPDATEs it;
--   * the shared lookups from the Postgres version (confirmed headcount,
--     "does the guide hold this cert", "units already committed") are
--     written inline as subqueries.
-- SQLite also allows one writer at a time, so two registrations racing for
-- the last seat are already serialised; no row locks needed.
-- "Now" is campus local time, to match the seeded meeting times.

-- =====================================================================
-- RULE 1 -- capacity: confirmed registrations may never exceed capacity;
--           overflow is waitlisted automatically.
-- =====================================================================

-- Only live sign-ups are checked. Recording history (a completed or
-- cancelled registration) is allowed on any trip.
CREATE TRIGGER reg_check_insert
BEFORE INSERT ON registrations
WHEN NEW.status IN ('confirmed', 'waitlisted')
BEGIN
    SELECT RAISE(ABORT, printf('trip %d is %s and is not accepting registrations', id, status))
      FROM trips WHERE id = NEW.trip_id AND status <> 'open';

    SELECT RAISE(ABORT, printf('member %d has a %s membership and cannot register',
                               id, membership_status))
      FROM members WHERE id = NEW.member_id AND membership_status <> 'active';
END;

-- One trigger with the steps in order, since SQLite does not promise an
-- order between separate triggers on the same event.
CREATE TRIGGER reg_after_insert
AFTER INSERT ON registrations
BEGIN
    -- Registering for a trip pays for it: the fee is taken here rather than
    -- being a second step staff have to remember.
    UPDATE registrations
       SET amount_paid_cents = (SELECT fee_cents FROM trips WHERE id = NEW.trip_id)
     WHERE id = NEW.id AND NEW.amount_paid_cents = 0 AND NEW.payment_status = 'paid';

    -- The new row is already counted, so "more than capacity" means it is the
    -- one that does not fit: it joins the waitlist instead.
    UPDATE registrations
       SET status = 'waitlisted', confirmed_at = NULL
     WHERE id = NEW.id AND NEW.status = 'confirmed'
       AND (SELECT count(*) FROM registrations
             WHERE trip_id = NEW.trip_id AND status = 'confirmed')
           > (SELECT capacity FROM trips WHERE id = NEW.trip_id);

    UPDATE registrations SET confirmed_at = registered_at
     WHERE id = NEW.id AND status IN ('confirmed', 'completed') AND confirmed_at IS NULL;
END;

-- Moving a registration to confirmed (staff override, or a promotion) has to
-- fit under capacity too.
CREATE TRIGGER reg_check_confirm
BEFORE UPDATE OF status ON registrations
WHEN NEW.status = 'confirmed' AND OLD.status <> 'confirmed'
BEGIN
    SELECT RAISE(ABORT, printf('cannot confirm registration %d: trip %d is at capacity (%d)',
                               NEW.id, t.id, t.capacity))
      FROM trips t
     WHERE t.id = NEW.trip_id
       AND (SELECT count(*) FROM registrations
             WHERE trip_id = t.id AND status = 'confirmed') >= t.capacity;
END;

CREATE TRIGGER reg_status_times
AFTER UPDATE OF status ON registrations
WHEN NEW.status <> OLD.status
BEGIN
    UPDATE registrations SET confirmed_at = datetime('now', 'localtime')
     WHERE id = NEW.id AND NEW.status = 'confirmed' AND NEW.confirmed_at IS NULL;

    UPDATE registrations SET cancelled_at = datetime('now', 'localtime')
     WHERE id = NEW.id AND NEW.status IN ('cancelled', 'no_show')
       AND OLD.status NOT IN ('cancelled', 'no_show') AND NEW.cancelled_at IS NULL;
END;

-- Capacity cannot be cut below the number of people already confirmed.
CREATE TRIGGER trip_capacity_guard
BEFORE UPDATE OF capacity ON trips
WHEN NEW.capacity < OLD.capacity
BEGIN
    SELECT RAISE(ABORT, printf('cannot reduce capacity of trip %d to %d: %d registrations are confirmed',
                               NEW.id, NEW.capacity, n))
      FROM (SELECT count(*) AS n FROM registrations
             WHERE trip_id = NEW.id AND status = 'confirmed')
     WHERE NEW.capacity < n;
END;

-- =====================================================================
-- RULE 2 -- when a confirmed spot is given up, the longest-waiting
--           waitlisted registration is promoted automatically.
-- =====================================================================

-- Fires only on a released confirmed seat, so it cannot loop: the promoted
-- row moves waitlisted -> confirmed. A cancelled trip promotes nobody.
CREATE TRIGGER reg_promote_on_release
AFTER UPDATE OF status ON registrations
WHEN OLD.status = 'confirmed' AND NEW.status IN ('cancelled', 'no_show')
BEGIN
    UPDATE registrations
       SET status = 'confirmed', confirmed_at = datetime('now', 'localtime')
     WHERE id = (SELECT w.id FROM registrations w
                  WHERE w.trip_id = NEW.trip_id AND w.status = 'waitlisted'
                  ORDER BY w.registered_at, w.id      -- registration order
                  LIMIT 1)
       AND (SELECT status FROM trips WHERE id = NEW.trip_id) = 'open'
       AND (SELECT count(*) FROM registrations
             WHERE trip_id = NEW.trip_id AND status = 'confirmed')
           < (SELECT capacity FROM trips WHERE id = NEW.trip_id);
END;

-- Same thing when a confirmed registration is deleted outright.
CREATE TRIGGER reg_promote_on_delete
AFTER DELETE ON registrations
WHEN OLD.status = 'confirmed'
BEGIN
    UPDATE registrations
       SET status = 'confirmed', confirmed_at = datetime('now', 'localtime')
     WHERE id = (SELECT w.id FROM registrations w
                  WHERE w.trip_id = OLD.trip_id AND w.status = 'waitlisted'
                  ORDER BY w.registered_at, w.id
                  LIMIT 1)
       AND (SELECT status FROM trips WHERE id = OLD.trip_id) = 'open'
       AND (SELECT count(*) FROM registrations
             WHERE trip_id = OLD.trip_id AND status = 'confirmed')
           < (SELECT capacity FROM trips WHERE id = OLD.trip_id);
END;

-- =====================================================================
-- RULE 3 -- a guide may only be assigned to a trip whose required
--           certification they hold, valid for the whole trip.
-- =====================================================================

-- "Valid for the whole trip" = issued on or before the first day and
-- expiring on or after the last day.
CREATE TRIGGER trip_guide_cert_insert
BEFORE INSERT ON trip_guides
BEGIN
    SELECT RAISE(ABORT, printf('guide %d cannot lead trip %d (%s): requires %s valid through %s',
                               NEW.guide_id, t.id, t.name, c.code, t.end_date))
      FROM trips t JOIN certifications c ON c.id = t.required_certification_id
     WHERE t.id = NEW.trip_id
       AND NOT EXISTS (
            SELECT 1 FROM guide_certifications gc
             WHERE gc.guide_id = NEW.guide_id
               AND gc.certification_id = t.required_certification_id
               AND gc.issued_on <= t.start_date
               AND gc.expires_on >= t.end_date);
END;

CREATE TRIGGER trip_guide_cert_update
BEFORE UPDATE OF trip_id, guide_id ON trip_guides
BEGIN
    SELECT RAISE(ABORT, printf('guide %d cannot lead trip %d (%s): requires %s valid through %s',
                               NEW.guide_id, t.id, t.name, c.code, t.end_date))
      FROM trips t JOIN certifications c ON c.id = t.required_certification_id
     WHERE t.id = NEW.trip_id
       AND NOT EXISTS (
            SELECT 1 FROM guide_certifications gc
             WHERE gc.guide_id = NEW.guide_id
               AND gc.certification_id = t.required_certification_id
               AND gc.issued_on <= t.start_date
               AND gc.expires_on >= t.end_date);
END;

-- Changing a trip's dates or requirement must not invalidate its roster.
CREATE TRIGGER trip_revalidate_guides
BEFORE UPDATE OF required_certification_id, start_date, end_date ON trips
WHEN NEW.required_certification_id IS NOT NULL
BEGIN
    SELECT RAISE(ABORT, printf('cannot change trip %d: assigned guide %d would no longer hold the required certification',
                               NEW.id, tg.guide_id))
      FROM trip_guides tg
     WHERE tg.trip_id = NEW.id
       AND NOT EXISTS (
            SELECT 1 FROM guide_certifications gc
             WHERE gc.guide_id = tg.guide_id
               AND gc.certification_id = NEW.required_certification_id
               AND gc.issued_on <= NEW.start_date
               AND gc.expires_on >= NEW.end_date);
END;

-- A certification cannot be revoked or shortened out from under an
-- assignment. These run AFTER so the check sees the table without the row.
CREATE TRIGGER guide_cert_update_guard
AFTER UPDATE ON guide_certifications
BEGIN
    SELECT RAISE(ABORT, printf('guide %d is assigned to trip %d (%s) which requires this certification through %s',
                               OLD.guide_id, t.id, t.name, t.end_date))
      FROM trip_guides tg JOIN trips t ON t.id = tg.trip_id
     WHERE tg.guide_id = OLD.guide_id
       AND t.required_certification_id = OLD.certification_id
       AND t.status NOT IN ('cancelled', 'completed')
       AND NOT EXISTS (
            SELECT 1 FROM guide_certifications gc
             WHERE gc.guide_id = OLD.guide_id
               AND gc.certification_id = t.required_certification_id
               AND gc.issued_on <= t.start_date
               AND gc.expires_on >= t.end_date);
END;

CREATE TRIGGER guide_cert_delete_guard
AFTER DELETE ON guide_certifications
BEGIN
    SELECT RAISE(ABORT, printf('guide %d is assigned to trip %d (%s) which requires this certification through %s',
                               OLD.guide_id, t.id, t.name, t.end_date))
      FROM trip_guides tg JOIN trips t ON t.id = tg.trip_id
     WHERE tg.guide_id = OLD.guide_id
       AND t.required_certification_id = OLD.certification_id
       AND t.status NOT IN ('cancelled', 'completed')
       AND NOT EXISTS (
            SELECT 1 FROM guide_certifications gc
             WHERE gc.guide_id = OLD.guide_id
               AND gc.certification_id = t.required_certification_id
               AND gc.issued_on <= t.start_date
               AND gc.expires_on >= t.end_date);
END;

-- =====================================================================
-- RULE 4 -- equipment cannot be double-booked across overlapping trips.
-- =====================================================================

-- "Committed" = units on reservations that are not checked back in, for
-- trips that are not cancelled, whose dates overlap this trip's dates.
-- Returned gear is back in the pool.
CREATE TRIGGER trip_equipment_insert
BEFORE INSERT ON trip_equipment
BEGIN
    SELECT RAISE(ABORT, printf('equipment %d (%s) is %s and cannot be checked out',
                               id, name, condition))
      FROM equipment WHERE id = NEW.equipment_id AND condition IN ('lost', 'retired');

    SELECT RAISE(ABORT, printf('only %d of %d "%s" available for %s to %s: %d already committed to overlapping trips',
                               total - committed, total, name, start_date, end_date, committed))
      FROM (SELECT e.name, e.total_quantity AS total, t.start_date, t.end_date,
                   (SELECT coalesce(sum(te.quantity), 0)
                      FROM trip_equipment te JOIN trips o ON o.id = te.trip_id
                     WHERE te.equipment_id = e.id
                       AND te.checked_in_at IS NULL
                       AND o.status <> 'cancelled'
                       AND o.start_date <= t.end_date AND o.end_date >= t.start_date) AS committed
              FROM equipment e, trips t
             WHERE e.id = NEW.equipment_id AND t.id = NEW.trip_id)
     WHERE NEW.checked_in_at IS NULL AND committed + NEW.quantity > total;
END;

-- Checking gear out does not change what is committed, so only changes to
-- the amount, the item, the trip, or un-returning gear are re-checked.
CREATE TRIGGER trip_equipment_update
BEFORE UPDATE OF quantity, equipment_id, trip_id, checked_in_at ON trip_equipment
WHEN NEW.checked_in_at IS NULL
BEGIN
    SELECT RAISE(ABORT, printf('only %d of %d "%s" available for %s to %s: %d already committed to overlapping trips',
                               total - committed, total, name, start_date, end_date, committed))
      FROM (SELECT e.name, e.total_quantity AS total, t.start_date, t.end_date,
                   (SELECT coalesce(sum(te.quantity), 0)
                      FROM trip_equipment te JOIN trips o ON o.id = te.trip_id
                     WHERE te.equipment_id = e.id
                       AND te.id <> NEW.id
                       AND te.checked_in_at IS NULL
                       AND o.status <> 'cancelled'
                       AND o.start_date <= t.end_date AND o.end_date >= t.start_date) AS committed
              FROM equipment e, trips t
             WHERE e.id = NEW.equipment_id AND t.id = NEW.trip_id)
     WHERE committed + NEW.quantity > total;
END;

-- Moving a trip's dates must not create an overcommitment either.
CREATE TRIGGER trip_dates_equipment_guard
BEFORE UPDATE OF start_date, end_date ON trips
BEGIN
    SELECT RAISE(ABORT, printf('cannot move trip %d to %s - %s: "%s" would be over-committed',
                               NEW.id, NEW.start_date, NEW.end_date, e.name))
      FROM trip_equipment te JOIN equipment e ON e.id = te.equipment_id
     WHERE te.trip_id = NEW.id AND te.checked_in_at IS NULL
       AND te.quantity + (
            SELECT coalesce(sum(o.quantity), 0)
              FROM trip_equipment o JOIN trips ot ON ot.id = o.trip_id
             WHERE o.equipment_id = te.equipment_id
               AND o.trip_id <> NEW.id
               AND o.checked_in_at IS NULL
               AND ot.status <> 'cancelled'
               AND ot.start_date <= NEW.end_date AND ot.end_date >= NEW.start_date)
           > e.total_quantity;
END;

-- Inventory cannot shrink below what is already committed. The worst case is
-- measured over each scheduled trip's window.
CREATE TRIGGER equipment_quantity_guard
BEFORE UPDATE OF total_quantity ON equipment
WHEN NEW.total_quantity < OLD.total_quantity
BEGIN
    SELECT RAISE(ABORT, printf('cannot reduce "%s" to %d: %d units are committed to scheduled trips',
                               NEW.name, NEW.total_quantity, peak))
      FROM (SELECT max((SELECT sum(o.quantity)
                          FROM trip_equipment o JOIN trips ot ON ot.id = o.trip_id
                         WHERE o.equipment_id = NEW.id
                           AND o.checked_in_at IS NULL
                           AND ot.status <> 'cancelled'
                           AND ot.start_date <= t.end_date AND ot.end_date >= t.start_date)) AS peak
              FROM trip_equipment te JOIN trips t ON t.id = te.trip_id
             WHERE te.equipment_id = NEW.id AND te.checked_in_at IS NULL
               AND t.status <> 'cancelled')
     WHERE NEW.total_quantity < peak;
END;

-- =====================================================================
-- RULE 5 -- no-show sweep: a confirmed member who missed a mandatory
--           pre-trip meeting loses the spot, which feeds rule 2.
-- =====================================================================
-- This one is time-driven, not row-driven, so no trigger can fire it.
-- The sweep is POST /admin/process-pre-trip-meetings (src/routes/admin.js):
-- one transaction that marks the no-shows, and reg_promote_on_release
-- above refills each seat from the waitlist.

-- ============================================================================
-- PART 2: REPORTING VIEWS (db/03_views.sql)
-- ============================================================================

-- Reporting views (brief section 7).
-- "Today" is campus local time, the same as the rule triggers.

-- Capacity / waitlist status per trip.
CREATE VIEW v_trip_capacity AS
SELECT t.id                AS trip_id,
       t.name,
       t.destination,
       t.difficulty,
       t.start_date,
       t.end_date,
       t.status,
       t.capacity,
       count(*) FILTER (WHERE r.status = 'confirmed')  AS confirmed,
       max(t.capacity - count(*) FILTER (WHERE r.status = 'confirmed'), 0) AS spots_open,
       count(*) FILTER (WHERE r.status = 'waitlisted') AS waitlisted,
       count(*) FILTER (WHERE r.status = 'cancelled')  AS cancelled,
       count(*) FILTER (WHERE r.status = 'no_show')    AS no_shows,
       count(*) FILTER (WHERE r.status = 'confirmed') >= t.capacity AS is_full
FROM trips t
LEFT JOIN registrations r ON r.trip_id = t.id
GROUP BY t.id;

-- Live waitlist position per waitlisted registration.
CREATE VIEW v_waitlist AS
SELECT r.id AS registration_id,
       r.trip_id,
       t.name AS trip_name,
       r.member_id,
       m.first_name || ' ' || m.last_name AS member_name,
       r.registered_at,
       row_number() OVER (PARTITION BY r.trip_id ORDER BY r.registered_at, r.id) AS position
FROM registrations r
JOIN trips   t ON t.id = r.trip_id
JOIN members m ON m.id = r.member_id
WHERE r.status = 'waitlisted';

-- Certifications expiring soon (or already expired), latest issue per pair.
CREATE VIEW v_certification_expiry AS
SELECT g.id AS guide_id,
       g.first_name || ' ' || g.last_name AS guide_name,
       g.email,
       c.code,
       c.name AS certification,
       gc.issued_on,
       gc.expires_on,
       CAST(julianday(gc.expires_on) - julianday(date('now', 'localtime')) AS INTEGER)
           AS days_until_expiry,
       CASE WHEN gc.expires_on < date('now', 'localtime')              THEN 'expired'
            WHEN gc.expires_on < date('now', 'localtime', '+30 days')  THEN 'critical'
            WHEN gc.expires_on < date('now', 'localtime', '+90 days')  THEN 'warning'
            ELSE 'ok' END AS urgency
FROM guide_certifications gc
JOIN guides g         ON g.id = gc.guide_id
JOIN certifications c ON c.id = gc.certification_id
WHERE gc.expires_on = (
        SELECT max(expires_on) FROM guide_certifications x
        WHERE x.guide_id = gc.guide_id AND x.certification_id = gc.certification_id);

-- Damage / loss rate per item, from returned checkouts.
CREATE VIEW v_equipment_health AS
SELECT e.id AS equipment_id,
       e.name,
       e.category,
       e.total_quantity,
       e.condition AS current_condition,
       count(te.id) FILTER (WHERE te.checked_in_at IS NOT NULL)   AS times_returned,
       count(te.id) FILTER (WHERE te.return_condition = 'damaged') AS times_damaged,
       count(te.id) FILTER (WHERE te.return_condition = 'lost')    AS times_lost,
       round(100.0 * count(te.id) FILTER (WHERE te.return_condition IN ('damaged', 'lost'))
             / nullif(count(te.id) FILTER (WHERE te.checked_in_at IS NOT NULL), 0), 1)
           AS damage_loss_rate_pct
FROM equipment e
LEFT JOIN trip_equipment te ON te.equipment_id = e.id
GROUP BY e.id;

-- Units of each item free during each trip that has some reserved.
-- Same "committed" definition as rule 4 in 02_rules.sql.
CREATE VIEW v_equipment_commitments AS
SELECT te.id AS checkout_id, e.id AS equipment_id, e.name, e.total_quantity,
       t.id AS trip_id, t.name AS trip_name, t.start_date, t.end_date,
       te.quantity, te.checked_out_at, te.checked_in_at, te.return_condition,
       e.total_quantity - (
           SELECT coalesce(sum(o.quantity), 0)
             FROM trip_equipment o JOIN trips ot ON ot.id = o.trip_id
            WHERE o.equipment_id = e.id
              AND o.checked_in_at IS NULL
              AND ot.status <> 'cancelled'
              AND ot.start_date <= t.end_date AND ot.end_date >= t.start_date)
           AS free_during_trip
FROM trip_equipment te
JOIN equipment e ON e.id = te.equipment_id
JOIN trips     t ON t.id = te.trip_id;

-- Per-member history and payment totals.
CREATE VIEW v_member_history AS
SELECT m.id AS member_id,
       m.first_name || ' ' || m.last_name AS member_name,
       m.email,
       m.membership_type,
       m.membership_status,
       count(r.id)                                         AS registrations,
       count(r.id) FILTER (WHERE r.status = 'completed')   AS trips_completed,
       count(r.id) FILTER (WHERE r.status = 'confirmed')   AS upcoming_confirmed,
       count(r.id) FILTER (WHERE r.status = 'waitlisted')  AS currently_waitlisted,
       count(r.id) FILTER (WHERE r.status = 'cancelled')   AS cancellations,
       count(r.id) FILTER (WHERE r.status = 'no_show')     AS no_shows,
       coalesce(sum(r.amount_paid_cents) FILTER (WHERE r.payment_status = 'paid'), 0)
           AS total_paid_cents,
       coalesce(sum(r.amount_paid_cents) FILTER (WHERE r.payment_status = 'refunded'), 0)
           AS refunded_cents
FROM members m
LEFT JOIN registrations r ON r.member_id = m.id
GROUP BY m.id;

-- Revenue by month of trip start.
CREATE VIEW v_revenue_by_month AS
SELECT strftime('%Y-%m', t.start_date)                                   AS month,
       count(DISTINCT t.id)                                               AS trips,
       count(r.id) FILTER (WHERE r.status IN ('confirmed', 'completed'))  AS seats_sold,
       coalesce(sum(r.amount_paid_cents) FILTER (WHERE r.payment_status = 'paid'), 0)
           AS collected_cents,
       coalesce(sum(r.amount_paid_cents) FILTER (WHERE r.payment_status = 'refunded'), 0)
           AS refunded_cents
FROM trips t
LEFT JOIN registrations r ON r.trip_id = t.id
GROUP BY 1
ORDER BY 1;

-- Trip roster, for guides and staff.
CREATE VIEW v_trip_roster AS
SELECT r.trip_id, t.name AS trip_name, r.id AS registration_id,
       m.id AS member_id, m.first_name || ' ' || m.last_name AS member_name,
       m.email, m.phone, r.status, r.payment_status, r.amount_paid_cents,
       r.attended_pre_trip_meeting, r.registered_at
FROM registrations r
JOIN trips   t ON t.id = r.trip_id
JOIN members m ON m.id = r.member_id;

-- ============================================================================
-- PART 3: DATA ADDED FOR CHECKPOINT 3 (db/04_seed.sql, part 2)
-- ============================================================================

BEGIN;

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
