#!/usr/bin/env bash
# Back up the exif-photo-blog Postgres database to ./backups/.
# Usage: ./backup-db.sh   (run from the repository root, next to docker-compose.yaml)
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p backups
STAMP="$(date +%Y%m%d-%H%M%S)"
OUT="backups/postgres-${STAMP}.sql"
# The variables POSTGRES_USER / POSTGRES_DB are already inside the container
# (env_file), so there is no need to source .env in this shell.
docker compose exec -T epb-postgres \
  sh -c 'pg_dump -U "$POSTGRES_USER" -d "$POSTGRES_DB" --no-owner --no-privileges' \
  > "$OUT"
if [ ! -s "$OUT" ]; then
  rm -f "$OUT"
  echo "backup failed: empty dump" >&2
  exit 1
fi
echo "Database backup written: $OUT"
echo "Copy this file somewhere outside the server (do not rely on the Docker volume alone)."
