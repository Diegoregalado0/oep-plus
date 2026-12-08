-- Demonstrates every rule in section 5 of the brief, both accepting and
-- rejecting. Runs inside a transaction that is rolled back, so it is
-- repeatable and leaves the data untouched.
--   npm run demo:rules        (runs this against a freshly built copy)
-- A rejected statement prints the trigger's message on its own line; the
-- shell keeps going because a failed statement only undoes itself.
.headers off
.mode list
PRAGMA foreign_keys = ON;
BEGIN;

SELECT '================================================================';
SELECT 'RULE 1  capacity is capped; overflow is waitlisted automatically';
SELECT '================================================================';
SELECT 'Snowshoe Badger Pass (trip 19): capacity ' || capacity || ', ' || confirmed
       || ' confirmed / ' || waitlisted || ' waitlisted'
  FROM v_trip_capacity WHERE trip_id = 19;

-- ACCEPTED, but put on the waitlist by the database
INSERT INTO registrations (trip_id, member_id) VALUES (19, 10);
SELECT 'ACCEPTED  Kofi Mensah asked for a seat on the full trip -> status = ' || status
       || ', waitlist position ' || (SELECT position FROM v_waitlist WHERE registration_id = r.id)
  FROM registrations r WHERE trip_id = 19 AND member_id = 10;

SELECT 'try: force waitlisted registration 107 (Jacob Huang) to confirmed';
UPDATE registrations SET status = 'confirmed' WHERE id = 107;

SELECT 'try: cut the capacity of Snowshoe Badger Pass to 1';
UPDATE trips SET capacity = 1 WHERE id = 19;

SELECT 'try: register Chris Okafor (suspended) for Death Valley Spring Break Backpacking';
INSERT INTO registrations (trip_id, member_id) VALUES (23, 3);

SELECT 'try: register for Hike Dewey Point, which already ran';
INSERT INTO registrations (trip_id, member_id) VALUES (5, 11);

SELECT 'try: register Kofi Mensah for Snowshoe Badger Pass a second time';
INSERT INTO registrations (trip_id, member_id) VALUES (19, 10);

SELECT '';
SELECT '================================================================';
SELECT 'RULE 2  cancelling a confirmed spot promotes the next in line';
SELECT '================================================================';
SELECT 'next in line on Snowshoe Badger Pass: ' || member_name || ' (registration ' || registration_id || ')'
  FROM v_waitlist WHERE trip_id = 19 AND position = 1;
UPDATE registrations SET status = 'cancelled', cancel_reason = 'demo' WHERE id = 99;
SELECT 'ACCEPTED  Mateo Rivera (registration 99) cancelled; Jacob Huang is now ' || status
  FROM registrations WHERE id = 107;
SELECT '          trip now ' || confirmed || ' confirmed / ' || waitlisted || ' waitlisted'
  FROM v_trip_capacity WHERE trip_id = 19;

SELECT '';
SELECT '================================================================';
SELECT 'RULE 3  guides need the trip''s certification, valid for the whole trip';
SELECT '================================================================';
INSERT INTO trip_guides (trip_id, guide_id, role) VALUES (23, 8, 'assistant');
SELECT 'ACCEPTED  Marcus Lee (WFR to 2028-01-10) added to Death Valley Spring Break Backpacking';

SELECT 'try: Luis Ramirez (WFA only, no WFR) on Death Valley Spring Break Backpacking';
INSERT INTO trip_guides (trip_id, guide_id, role) VALUES (23, 6, 'assistant');

SELECT 'try: Aisha Bello (WFR expires 2026-12-30) on Death Valley in March 2027';
INSERT INTO trip_guides (trip_id, guide_id, role) VALUES (23, 9, 'assistant');

SELECT 'try: move Pinnacles Rock Climbing past Jordan Blake''s SPI expiry (2027-03-02)';
UPDATE trips SET start_date = '2027-07-01', end_date = '2027-07-02' WHERE id = 22;

SELECT 'try: delete Maya Ortiz''s current WFR while she leads WFR trips';
DELETE FROM guide_certifications WHERE guide_id = 1 AND certification_id = 1 AND issued_on = '2025-06-01';

SELECT 'try: give Pinnacles Rock Climbing a second lead guide';
INSERT INTO trip_guides (trip_id, guide_id, role) VALUES (22, 9, 'lead');

SELECT '';
SELECT '================================================================';
SELECT 'RULE 4  equipment cannot be double-booked across overlapping trips';
SELECT '================================================================';
SELECT '4-Person Tent: ' || total_quantity || ' owned, 4 committed to Snowshoe Badger Pass (Jan 23-24)'
  FROM equipment WHERE id = 1;
INSERT INTO trip_equipment (trip_id, equipment_id, quantity) VALUES (20, 1, 2);
SELECT 'ACCEPTED  2 tents reserved for Henry Cowell Redwoods Overnight, same weekend';

INSERT INTO trip_equipment (trip_id, equipment_id, quantity) VALUES (10, 1, 6);
SELECT 'ACCEPTED  all 6 tents reserved for Lembert Dome on Jan 16-17, which does not overlap';

SELECT 'try: move Lembert Dome onto the Jan 23-24 weekend with its 6 tents';
UPDATE trips SET start_date = '2027-01-23', end_date = '2027-01-24' WHERE id = 10;

INSERT INTO trip_equipment (trip_id, equipment_id, quantity) VALUES (24, 10, 1);
SELECT 'ACCEPTED  1 Satellite Messenger reserved for Yosemite Wildflower Hike (Apr 17)';
SELECT 'try: move the wildflower hike into Death Valley week (both messengers are out then)';
UPDATE trips SET start_date = '2027-03-21', end_date = '2027-03-21' WHERE id = 24;

SELECT 'try: write off tents below what Badger Pass and Henry Cowell already hold';
UPDATE equipment SET total_quantity = 5 WHERE id = 1;

SELECT 'try: check out the retired 2014 dome tents';
INSERT INTO trip_equipment (trip_id, equipment_id, quantity) VALUES (24, 18, 1);

SELECT '';
SELECT '================================================================';
SELECT 'RULE 5  missing the pre-trip meeting gives the seat to the waitlist';
SELECT '================================================================';
-- The app runs this sweep in src/routes/admin.js inside one transaction.
-- Here it is as plain SQL: the same UPDATE, and the promotion trigger from
-- rule 2 refills each seat.
SELECT 'Point Reyes Coastal Backpacking, meeting 2026-12-03 18:00, before the sweep:';
SELECT '  ' || member_name || '  ' || status || '  attended=' || attended_pre_trip_meeting
  FROM v_trip_roster WHERE trip_id = 18 ORDER BY registered_at;

UPDATE registrations
   SET status = 'no_show', cancel_reason = 'missed mandatory pre-trip meeting'
 WHERE id IN (SELECT r.id FROM registrations r JOIN trips t ON t.id = r.trip_id
               WHERE t.status = 'open'
                 AND t.pre_trip_meeting_at <= '2026-12-07 09:00:00'
                 AND r.status = 'confirmed' AND r.attended_pre_trip_meeting = 0
                 AND r.confirmed_at <= t.pre_trip_meeting_at);

SELECT 'after the sweep as of 2026-12-07:';
SELECT '  ' || member_name || '  ' || status || '  attended=' || attended_pre_trip_meeting
  FROM v_trip_roster WHERE trip_id = 18 ORDER BY registered_at;

ROLLBACK;
