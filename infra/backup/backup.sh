#!/bin/sh
# Full logical backup of the JOSENT database: one compressed pg_dump file plus
# its SHA-256, then old backups beyond RETENTION_DAYS are removed.
# Connection: libpq variables (PGHOST, PGUSER, PGPASSWORD, PGDATABASE). The user
# must bypass row-level security (tables use FORCE RLS), e.g. the superuser.
# Production uses the managed database's daily backups and point-in-time recovery;
# this script is the portable baseline and what CI exercises.
set -eu
DIR="${BACKUP_DIR:-/backups}"
KEEP="${RETENTION_DAYS:-14}"
mkdir -p "$DIR"
name="josent-$(date -u +%Y%m%dT%H%M%SZ).dump"
pg_dump --format=custom --compress=9 --no-password --file="$DIR/$name.part"
mv "$DIR/$name.part" "$DIR/$name"
(cd "$DIR" && sha256sum "$name" > "$name.sha256")
find "$DIR" -name 'josent-*.dump*' -type f -mtime "+$KEEP" -delete
echo "backup ok: $name ($(du -h "$DIR/$name" | cut -f1))"
