import Database from 'better-sqlite3';
import { fileURLToPath } from 'node:url';

// One file, one connection. OEP_DB lets the test suite point at a scratch copy.
const file = process.env.OEP_DB || fileURLToPath(new URL('../oep.sqlite3', import.meta.url));
const db = new Database(file, { fileMustExist: true });
db.pragma('foreign_keys = ON');   // off by default in SQLite, per connection

// SQL uses numbered placeholders (?1, ?2 ...) so a value can be referenced
// twice. better-sqlite3 binds those from an object keyed 1, 2, ...
// SQLite has no boolean type, so true/false are stored as 1/0.
function bind(params = []) {
  const out = {};
  params.forEach((v, i) => {
    out[i + 1] = v === undefined ? null : typeof v === 'boolean' ? Number(v) : v;
  });
  return out;
}

// Same { rows, rowCount } shape the routes used before. better-sqlite3 is
// synchronous; callers still await it, which is harmless.
export function query(text, params) {
  const stmt = db.prepare(text);
  if (stmt.reader) {
    const rows = stmt.all(bind(params));
    return { rows, rowCount: rows.length };
  }
  const info = stmt.run(bind(params));
  return { rows: [], rowCount: info.changes };
}

// Node runs one request at a time on this connection, and fn only awaits
// query(), which never yields, so nothing else can slip into the transaction.
export async function tx(fn) {
  db.exec('BEGIN IMMEDIATE');
  try {
    const result = await fn({ query });
    db.exec('COMMIT');
    return result;
  } catch (err) {
    db.exec('ROLLBACK');
    throw err;
  }
}

export const close = () => db.close();

// SQLite error codes, mapped to HTTP status. RAISE(ABORT, ...) in a rule
// trigger comes back as SQLITE_CONSTRAINT_TRIGGER.
const STATUS_BY_CODE = {
  SQLITE_CONSTRAINT_TRIGGER: 409,    // a business rule said no
  SQLITE_CONSTRAINT_UNIQUE: 409,     // duplicate registration, second lead guide
  SQLITE_CONSTRAINT_PRIMARYKEY: 409,
  SQLITE_CONSTRAINT_CHECK: 400,      // bad enum value, bad dates
  SQLITE_CONSTRAINT_FOREIGNKEY: 400,
  SQLITE_CONSTRAINT_NOTNULL: 400,
  SQLITE_MISMATCH: 400,
  SQLITE_RANGE: 400,
};

export function httpStatusForDbError(err) {
  return STATUS_BY_CODE[err.code] || 500;
}
