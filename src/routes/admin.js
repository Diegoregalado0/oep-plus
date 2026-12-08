import { Router } from 'express';
import { query, tx } from '../db.js';
import { wrap, badRequest } from '../errors.js';
import { requireRole } from '../auth.js';

const router = Router();
router.use(requireRole('staff'));

// Rule 5. In production this runs on a schedule (cron hitting this endpoint);
// it is exposed so staff can also run it on demand. as_of lets the demo replay
// a meeting date; it defaults to now.
router.post('/process-pre-trip-meetings', wrap(async (req, res) => {
  const asOf = req.body?.as_of ? new Date(req.body.as_of) : new Date();
  if (Number.isNaN(asOf.getTime())) throw badRequest('as_of must be a date and time');
  // Meeting times are stored as campus local time, so compare in local time.
  const local = new Date(asOf - asOf.getTimezoneOffset() * 60000)
    .toISOString().slice(0, 19).replace('T', ' ');

  const result = await tx(async (db) => {
    // Confirmed, did not attend, meeting has happened. Someone promoted after
    // the meeting had already happened is not a no-show.
    const { rows: missed } = await db.query(
      `SELECT r.id, r.trip_id, r.member_id
         FROM registrations r JOIN trips t ON t.id = r.trip_id
        WHERE t.pre_trip_meeting_at IS NOT NULL
          AND t.pre_trip_meeting_at <= ?1
          AND t.status = 'open'
          AND r.status = 'confirmed'
          AND r.attended_pre_trip_meeting = 0
          AND (r.confirmed_at IS NULL OR r.confirmed_at <= t.pre_trip_meeting_at)
        ORDER BY r.trip_id, r.registered_at, r.id`, [local]);

    const noShows = [];
    const promotions = [];
    for (const r of missed) {
      // Whoever is first in line now is who the promotion trigger will pick.
      const { rows: next } = await db.query(
        `SELECT registration_id, member_id FROM v_waitlist
          WHERE trip_id = ?1 AND position = 1`, [r.trip_id]);

      await db.query(
        `UPDATE registrations
            SET status = 'no_show', cancel_reason = 'missed mandatory pre-trip meeting'
          WHERE id = ?1`, [r.id]);
      noShows.push({ trip_id: r.trip_id, registration_id: r.id, member_id: r.member_id, action: 'no_show' });

      if (next.length) {
        const { rows: after } = await db.query(
          'SELECT status FROM registrations WHERE id = ?1', [next[0].registration_id]);
        if (after[0].status === 'confirmed') {
          promotions.push({ trip_id: r.trip_id, registration_id: next[0].registration_id,
                            member_id: next[0].member_id, action: 'promoted' });
        }
      }
    }

    await db.query(
      `UPDATE trips SET meeting_processed_at = ?1
        WHERE pre_trip_meeting_at IS NOT NULL AND pre_trip_meeting_at <= ?1 AND status = 'open'`,
      [local]);
    return { no_shows: noShows, promotions };
  });

  res.json({ as_of: local, ...result });
}));

// Certification catalog.
router.get('/certifications', wrap(async (_req, res) => {
  const { rows } = await query('SELECT * FROM certifications ORDER BY code');
  res.json(rows);
}));

router.post('/certifications', wrap(async (req, res) => {
  const b = req.body;
  const { rows } = await query(
    `INSERT INTO certifications (code, name, issuing_body, description, validity_months)
     VALUES (?1,?2,?3,?4,?5) RETURNING *`,
    [b.code, b.name, b.issuing_body ?? null, b.description ?? null, b.validity_months ?? null]);
  res.status(201).json(rows[0]);
}));

export default router;
