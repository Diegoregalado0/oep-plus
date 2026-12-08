-- OEP+ : UC Merced Outdoor Experience Program
-- Schema and constraints, SQLite3. Same tables as the Checkpoint 2 database.
-- SQLite has no enum types, so each Postgres enum is a TEXT column with a
-- CHECK list. Dates are 'YYYY-MM-DD' text and timestamps 'YYYY-MM-DD HH:MM:SS',
-- which sort and compare correctly as strings. Booleans are 0/1.
-- The business rules live in 02_rules.sql as triggers.

BEGIN;

-- ------------------------------------------------------------------- members

CREATE TABLE members (
    id                INTEGER PRIMARY KEY,
    first_name        TEXT NOT NULL CHECK (length(trim(first_name)) > 0),
    last_name         TEXT NOT NULL CHECK (length(trim(last_name)) > 0),
    email             TEXT NOT NULL UNIQUE
                      CHECK (email LIKE '%_@_%.%' AND instr(email, ' ') = 0),
    phone             TEXT,
    membership_type   TEXT NOT NULL
                      CHECK (membership_type IN ('student', 'faculty', 'staff', 'alumni', 'community')),
    membership_status TEXT NOT NULL DEFAULT 'active'
                      CHECK (membership_status IN ('active', 'suspended', 'expired')),
    joined_on         TEXT NOT NULL DEFAULT (date('now')),
    created_at        TEXT NOT NULL DEFAULT (datetime('now'))
);

-- -------------------------------------------------------------------- guides

CREATE TABLE guides (
    id         INTEGER PRIMARY KEY,
    first_name TEXT NOT NULL CHECK (length(trim(first_name)) > 0),
    last_name  TEXT NOT NULL CHECK (length(trim(last_name)) > 0),
    email      TEXT NOT NULL UNIQUE,
    phone      TEXT,
    hired_on   TEXT NOT NULL DEFAULT (date('now')),
    active     INTEGER NOT NULL DEFAULT 1 CHECK (active IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT (datetime('now'))
);

-- Reusable catalog of certification types. Not tied to any guide.
CREATE TABLE certifications (
    id               INTEGER PRIMARY KEY,
    code             TEXT NOT NULL UNIQUE,   -- 'WFR', 'CPR', 'SWIFTWATER'
    name             TEXT NOT NULL,
    issuing_body     TEXT,
    description      TEXT,
    validity_months  INTEGER CHECK (validity_months IS NULL OR validity_months > 0)
);

-- M:N -- many guides hold the same certification; a guide holds many.
-- Re-certification history is kept: the PK includes issued_on.
CREATE TABLE guide_certifications (
    guide_id         INTEGER NOT NULL REFERENCES guides(id) ON DELETE CASCADE,
    certification_id INTEGER NOT NULL REFERENCES certifications(id) ON DELETE RESTRICT,
    issued_on        TEXT NOT NULL,
    expires_on       TEXT NOT NULL,
    certificate_no   TEXT,
    PRIMARY KEY (guide_id, certification_id, issued_on),
    CHECK (expires_on > issued_on)
);
CREATE INDEX gc_lookup ON guide_certifications (certification_id, guide_id, expires_on);

-- --------------------------------------------------------------------- trips

CREATE TABLE trips (
    id                        INTEGER PRIMARY KEY,
    name                      TEXT NOT NULL CHECK (length(trim(name)) > 0),
    destination               TEXT,
    description               TEXT,
    difficulty                TEXT NOT NULL CHECK (difficulty IN ('easy', 'moderate', 'strenuous')),
    start_date                TEXT NOT NULL,
    end_date                  TEXT NOT NULL,
    capacity                  INTEGER NOT NULL CHECK (capacity > 0),
    fee_cents                 INTEGER NOT NULL DEFAULT 0 CHECK (fee_cents >= 0),
    required_certification_id INTEGER REFERENCES certifications(id) ON DELETE RESTRICT,
    pre_trip_meeting_at       TEXT,     -- NULL = no mandatory meeting
    meeting_processed_at      TEXT,     -- set by the no-show sweep
    status                    TEXT NOT NULL DEFAULT 'open'
                              CHECK (status IN ('draft', 'open', 'cancelled', 'completed')),
    created_at                TEXT NOT NULL DEFAULT (datetime('now')),
    CHECK (end_date >= start_date)
);
CREATE INDEX trips_dates ON trips (start_date, end_date);
CREATE INDEX trips_status ON trips (status);

-- M:N -- a trip needs several guides, a guide leads several trips.
CREATE TABLE trip_guides (
    trip_id     INTEGER NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
    guide_id    INTEGER NOT NULL REFERENCES guides(id) ON DELETE RESTRICT,
    role        TEXT NOT NULL DEFAULT 'assistant'
                CHECK (role IN ('lead', 'assistant', 'trainee')),
    assigned_at TEXT NOT NULL DEFAULT (datetime('now')),
    PRIMARY KEY (trip_id, guide_id)
);
-- At most one lead guide per trip.
CREATE UNIQUE INDEX trip_one_lead ON trip_guides (trip_id) WHERE role = 'lead';

-- ----------------------------------------------------------------- equipment

CREATE TABLE equipment (
    id             INTEGER PRIMARY KEY,
    name           TEXT NOT NULL,
    category       TEXT NOT NULL,
    total_quantity INTEGER NOT NULL CHECK (total_quantity >= 0),
    condition      TEXT NOT NULL DEFAULT 'good'
                   CHECK (condition IN ('new', 'good', 'fair', 'poor', 'damaged', 'lost', 'retired')),
    purchased_on   TEXT,
    notes          TEXT,
    UNIQUE (name, category)
);

-- M:N with attributes -- gear is committed to a trip for that trip's dates.
CREATE TABLE trip_equipment (
    id               INTEGER PRIMARY KEY,
    trip_id          INTEGER NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
    equipment_id     INTEGER NOT NULL REFERENCES equipment(id) ON DELETE RESTRICT,
    quantity         INTEGER NOT NULL CHECK (quantity > 0),
    checked_out_at   TEXT,
    checked_in_at    TEXT,
    return_condition TEXT CHECK (
        return_condition IS NULL OR
        return_condition IN ('new', 'good', 'fair', 'poor', 'damaged', 'lost', 'retired')
    ),
    notes            TEXT,
    UNIQUE (trip_id, equipment_id),
    CHECK (checked_in_at IS NULL OR checked_out_at IS NOT NULL),
    CHECK (checked_in_at IS NULL OR checked_in_at >= checked_out_at),
    CHECK (return_condition IS NULL OR checked_in_at IS NOT NULL)
);
CREATE INDEX te_equipment ON trip_equipment (equipment_id, trip_id);

-- ------------------------------------------------------------- registrations

CREATE TABLE registrations (
    id                        INTEGER PRIMARY KEY,
    trip_id                   INTEGER NOT NULL REFERENCES trips(id) ON DELETE CASCADE,
    member_id                 INTEGER NOT NULL REFERENCES members(id) ON DELETE RESTRICT,
    status                    TEXT NOT NULL DEFAULT 'confirmed'
                              CHECK (status IN ('confirmed', 'waitlisted', 'cancelled', 'completed', 'no_show')),
    registered_at             TEXT NOT NULL DEFAULT (datetime('now')),
    confirmed_at              TEXT,
    cancelled_at              TEXT,
    cancel_reason             TEXT,
    -- Registering for a trip pays for it, so there is no unpaid state.
    payment_status            TEXT NOT NULL DEFAULT 'paid'
                              CHECK (payment_status IN ('paid', 'refunded', 'waived')),
    amount_paid_cents         INTEGER NOT NULL DEFAULT 0 CHECK (amount_paid_cents >= 0),
    attended_pre_trip_meeting INTEGER NOT NULL DEFAULT 0 CHECK (attended_pre_trip_meeting IN (0, 1)),
    UNIQUE (trip_id, member_id)   -- one registration per member per trip
);
CREATE INDEX reg_queue ON registrations (trip_id, status, registered_at, id);
CREATE INDEX reg_member ON registrations (member_id);

COMMIT;
