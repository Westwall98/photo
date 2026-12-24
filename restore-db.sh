#!/usr/bin/env bash
# Restore a pg_dump .sql backup into the compose Postgres database.
# Typical use after losing the volume:  docker compose down -v  then
#   ./restore-db.sh backups/postgres-YYYYmmdd-HHMMSS.sql
# The target database should be empty/fresh; the app creates its own tables
# when the DB is empty, so restore before the app container starts.
set -euo pipefail
cd "$(dirname "$0")"
if [ $# -ne 1 ]; then
  echo "Usage: $0 <backup.sql>" >&2
  exit 1
fi
FILE="$1"
if [ ! -f "$FILE" ]; then
  echo "backup file not found: $FILE" >&2
  exit 1
fi
# Start just Postgres and wait for its healthcheck
docker compose up -d --wait epb-postgres
# Restore with the DB variables from inside the container
docker compose exec -T epb-postgres \
  sh -c 'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' < "$FILE"
# Bring the rest of the stack back up
docker compose up -d
echo "Restored database from: $FILE"
