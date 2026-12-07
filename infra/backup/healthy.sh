#!/bin/sh
# Container healthcheck for loop.sh: healthy only if a backup passed its
# restore test within the last two intervals.
INTERVAL="${INTERVAL:-86400}"
[ -f /tmp/last-ok ] || exit 1
age=$(( $(date +%s) - $(cat /tmp/last-ok) ))
[ "$age" -lt $(( INTERVAL * 2 )) ]
