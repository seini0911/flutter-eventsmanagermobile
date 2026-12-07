#!/bin/sh
# Proves the latest backup can be restored: checksum, full restore into a
# scratch database, then checks on the restored copy:
#   - every table of the live schema exists,
#   - row-level security is still enabled and forced where it was,
#   - the audit log's hash chain is intact (data restored exactly),
#   - row counts are present (restored ≤ live for append-only audit_log).
# The scratch database is always dropped. Exit code ≠ 0 on any failure.
set -eu
DIR="${BACKUP_DIR:-/backups}"
LIVE="${PGDATABASE:-josent}"
SCRATCH="josent_restore_check"
latest=$(ls -1t "$DIR"/josent-*.dump 2>/dev/null | head -1)
[ -n "$latest" ] || { echo "no backup found in $DIR"; exit 1; }
(cd "$DIR" && sha256sum -c "$(basename "$latest").sha256" >/dev/null) || { echo "checksum mismatch: $latest"; exit 1; }

q() { psql --no-psqlrc -v ON_ERROR_STOP=1 -At -d "$1" -c "$2"; }
cleanup() { psql --no-psqlrc -q -d postgres -c "DROP DATABASE IF EXISTS $SCRATCH WITH (FORCE)" >/dev/null 2>&1 || true; }
trap cleanup EXIT
cleanup
q postgres "CREATE DATABASE $SCRATCH" >/dev/null
pg_restore --exit-on-error --no-password -d "$SCRATCH" "$latest"

fail=0
check() { if [ "$2" = "$3" ]; then echo "  ok   $1"; else echo "  FAIL $1 (expected $3, got $2)"; fail=1; fi; }

tables="SELECT string_agg(relname || ':' || relrowsecurity || relforcerowsecurity, ',' ORDER BY relname)
        FROM pg_class WHERE relkind = 'r' AND relnamespace = 'public'::regnamespace"
check "tables and row-level security match the live database" "$(q "$SCRATCH" "$tables")" "$(q "$LIVE" "$tables")"

broken=$(q "$SCRATCH" "SELECT coalesce(min(seq), 0) FROM (
  SELECT a.seq,
         a.prev_hash = coalesce(lag(a.hash) OVER (ORDER BY a.seq), decode(repeat('00', 32), 'hex')) AS link_ok,
         a.hash = sha256(a.prev_hash || audit_payload(a)) AS hash_ok
  FROM audit_log a) c WHERE NOT (link_ok AND hash_ok)")
check "audit log hash chain intact" "$broken" "0"

restored=$(q "$SCRATCH" "SELECT count(*) FROM audit_log")
live=$(q "$LIVE" "SELECT count(*) FROM audit_log")
check "audit entries restored (none newer than live)" "$([ "$restored" -le "$live" ] && echo yes || echo no)" "yes"
echo "  info rows: users=$(q "$SCRATCH" 'SELECT count(*) FROM app_user') tenants=$(q "$SCRATCH" 'SELECT count(*) FROM tenant') payments=$(q "$SCRATCH" 'SELECT count(*) FROM payment') audit=$restored"

[ "$fail" = 0 ] && echo "restore test ok: $(basename "$latest")" || { echo "restore test FAILED: $(basename "$latest")"; exit 1; }
