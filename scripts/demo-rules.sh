#!/usr/bin/env bash
# Exercise every business rule in section 5, accepted and rejected cases.
# Builds a throwaway copy of the database so oep.sqlite3 is left alone.
set -euo pipefail
cd "$(dirname "$0")/.."

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
./scripts/reset-db.sh "$tmp/demo.sqlite3" >/dev/null

# sqlite3 reports a rejected statement as "Runtime error near line N: msg (19)".
# Rejections are the point here, so a nonzero exit from sqlite3 is expected.
{ sqlite3 "$tmp/demo.sqlite3" < db/05_rule_demo.sql 2>&1 || true; } \
  | sed -E 's/^Runtime error near line [0-9]+: (.*) \([0-9]+\)$/REJECTED  \1/'
