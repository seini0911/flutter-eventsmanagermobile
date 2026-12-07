#!/bin/sh
# Scheduled backups on a server: a backup, then its restore test, every
# INTERVAL seconds (default daily). healthy.sh reports the result.
set -u
INTERVAL="${INTERVAL:-86400}"
while true; do
  if sh /scripts/backup.sh && sh /scripts/restore-test.sh; then
    date +%s > /tmp/last-ok
  else
    echo "BACKUP FAILED" >&2
  fi
  sleep "$INTERVAL"
done
