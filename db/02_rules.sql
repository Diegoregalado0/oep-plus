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
