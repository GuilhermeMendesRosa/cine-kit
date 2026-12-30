#!/bin/bash
# Runs a command and, when it fails, turns its errors into annotations.
log="$(mktemp)"
"$@" 2>&1 | tee "$log"
status=${PIPESTATUS[0]}
if [ "$status" -ne 0 ]; then
    errors="$(grep -E 'error:|✘|failed' "$log" | sed "s|$PWD/||" | sort -u | head -60)"
    [ -n "$errors" ] || errors="$(tail -30 "$log")"
    printf '::error title=%s::%s\n' "$1" "$(printf '%s' "$errors" | sed 's/%/%25/g' | awk '{printf "%s%%0A", $0}')"
fi
exit "$status"
