#!/usr/bin/env bash
# Rebuild the database file from scratch and load seed data.
#   ./scripts/reset-db.sh            -> oep.sqlite3 at the repo root
#   ./scripts/reset-db.sh other.db   -> somewhere else (the tests use this)
set -euo pipefail
cd "$(dirname "$0")/.."

DB="${1:-oep.sqlite3}"
rm -f "$DB" "$DB-journal" "$DB-wal" "$DB-shm"

for f in db/01_schema.sql db/02_rules.sql db/03_views.sql db/04_seed.sql; do
  echo "applying $f"
  sqlite3 -bail "$DB" < "$f"
done
echo "database ready: $DB"
