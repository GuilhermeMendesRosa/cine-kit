#!/bin/bash
# Opens the built app, drives it through the remote's own API and reports the text on each screen.
set -u
mkdir -p screens
api=http://127.0.0.1:8686/api
press() { for b in "$@"; do curl -s -m 5 -X POST -H 'Content-Type: application/json' -d "{\"button\":\"$b\"}" "$api/press" >/dev/null; sleep 0.4; done; }
shot() { sleep "${2:-1}"; screencapture -x "screens/$1.png"; }

swiftc -O .github/branch-check/ocr.swift -o /tmp/ocr
open .build/CineKit.app
for _ in $(seq 40); do curl -s -m 2 "$api/state" && break; sleep 0.5; done
echo
shot 01-window 3
press power
shot 02-fullscreen 6
press right right
shot 03-moved
curl -s "$api/state" > /tmp/state
text="$(/tmp/ocr screens/*.png 2>&1)
state: $(cat /tmp/state)
crashes: $(ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i cinekit)"
echo "$text"
printf '::notice title=screens::%s\n' "$(printf '%s' "$text" | sed 's/%/%25/g' | awk '{printf "%s%%0A", $0}')"
