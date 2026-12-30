#!/bin/bash
# Counts how often the first screen opened after a launch, or after the power button, does not take the keys.
. .github/branch-check/lib.sh
on_settings() { shot "$1"; /tmp/ocr "screens/$1.png" | grep -q "Configurações"; }
measure() {
    press up ok; sleep 1.2
    on_settings "$1-opened" || { log+=" $1:did-not-open"; return; }
    press up ok; sleep 1.2 # Voltar, which only works with the keyboard focus.
    if on_settings "$1-left"; then log+=" $1:LOST"; press back; sleep 1; else log+=" $1:ok"; fi
}
log=""
for i in 1 2 3; do
    start_app; measure "launch$i"; measure "again$i"
    press power; sleep 5; full_screen; measure "power$i"
    osascript -e 'quit app "CineKit"'; sleep 3
done
annotate notice "focus $1" "$log"
