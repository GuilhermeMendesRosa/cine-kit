#!/bin/bash
# Counts how often a screen opens without the keyboard focus: Voltar in the settings only works with it.
. .github/branch-check/lib.sh
on_settings() { shot "$1"; /tmp/ocr "screens/$1.png" | grep -q "Configurações"; }
start_app
opened=0; lost=0; closed=0; log=""
for i in $(seq 25); do
    press up ok; sleep 1.2
    on_settings "$i-opened" || { closed=$((closed + 1)); log+=" $i:home-lost"; continue; }
    opened=$((opened + 1))
    press up ok; sleep 1.2
    if on_settings "$i-left"; then lost=$((lost + 1)); log+=" $i:settings-lost"; press back; sleep 1; else rm -f "screens/$i-"*.png; fi
done
annotate notice "focus $1" "opened $opened, settings without focus $lost, home without focus $closed.$log"
