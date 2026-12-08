# OEP+

Trip and expedition management for the UC Merced Outdoor Experience Program.
Members sign up for trips, staff run trips, gear and guides, and the database
enforces the program's rules. CSE 111, Fall 2026.

The database is SQLite3 (`oep.sqlite3`). The app is a small Node/Express API
with a web console in front of it, so every database operation is picked from
a menu and filled in from a form. All user input is passed as bound
parameters, never pasted into SQL.

## Run it

Needs Node 20+ and the `sqlite3` command line tool.

```
npm install
npm run db:reset     # rebuild oep.sqlite3 from db/01..04
npm start            # http://localhost:3000
```

Open http://localhost:3000, pick a role, and use the tabs. The API log on the
right shows each request and what came back.

Other scripts:

```
npm test             # 51 end-to-end checks against a fresh copy of the database
npm run demo:rules   # every business rule, accepted and rejected, in plain SQL
npm run dev          # npm start, restarting on file changes
```

The built `oep.sqlite3` is committed, so `npm start` works without a reset.
`npm test` and `npm run demo:rules` use a scratch copy and leave it alone.

## Roles

Authentication is out of scope, so each request says who it is with headers
(the console sets these for you):

| X-Role   | X-User-Id   | Can do |
|----------|-------------|--------|
| `guest`  | none        | browse open trips |
| `member` | members.id  | browse, register and cancel for themselves, see own history |
| `guide`  | guides.id   | own certifications, own trips and their rosters |
| `staff`  | none        | everything: trips, guides, gear, overrides, reports, no-show sweep |

## The five rules

All of them are enforced in the database, so the `sqlite3` shell gets the same
refusals as the web console. A refusal comes back from the API as 409.

1. **Capacity.** Confirmed registrations never exceed capacity. A sign-up for a
   full trip is waitlisted automatically.
2. **Waitlist promotion.** When a confirmed seat is cancelled or lost, the
   longest-waiting person is confirmed automatically.
3. **Guide certification.** A guide can only be assigned to a trip if they hold
   its required certification for the whole trip. Trip date changes and
   certification deletes are checked too.
4. **Equipment.** Gear cannot be committed to overlapping trips beyond what the
   program owns. Lost and retired gear cannot go out.
5. **Pre-trip meeting.** Confirmed members who missed a mandatory meeting are
   marked no-show, and their seats go to the waitlist (rule 2).

Rules 1 to 4 are triggers in `db/02_rules.sql`. Rule 5 is driven by time, not
by a row change, so it is the staff action `POST /admin/process-pre-trip-meetings`
in `src/routes/admin.js`, which runs in one transaction and lets the rule 2
trigger refill the seats.

## Where things are

| Path | What |
|------|------|
| `db/01_schema.sql` | tables, constraints, indexes (same as Checkpoint 2) |
| `db/02_rules.sql` | rule triggers |
| `db/03_views.sql` | the 8 reporting views |
| `db/04_seed.sql` | Checkpoint 2 data plus the Checkpoint 3 additions |
| `db/05_rule_demo.sql` | rule demonstration, rolled back at the end |
| `Checkpoint3-script.sql` | SQL changes since Checkpoint 2 |
| `src/routes/` | one file per area; every query is in here |
| `public/index.html` | the web console |
| `SCHEMA.html` | table-by-table schema reference |
