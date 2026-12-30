#!/bin/bash
# Shared by drive.sh and focus.sh: controls the app through the remote's own API and reads the text on the screen.
set -u
mkdir -p screens
api=http://127.0.0.1:8686/api
support=~/Library/Application\ Support/CineKit
failures=""
post() { curl -s -m 5 -X POST -H 'Content-Type: application/json' -d "$2" "$api/$1" >/dev/null; }
press() { for b in "$@"; do post press "{\"button\":\"$b\"}"; sleep "${gap:-0.5}"; done; }
times() { for _ in $(seq "$1"); do press "$2"; done; }
erase() { gap=0.1 times "$1" delete; sleep 0.5; }
type_text() { post text "{\"text\":\"$1\"}"; sleep 0.7; }
shot() { screencapture -x "screens/$1.png"; }
missing() {
    local seen="$1" wanted; shift
    for wanted in "$@"; do
        if [ "${wanted#!}" != "$wanted" ]; then
            grep -qiF -- "${wanted#!}" <<<"$seen" && echo "unexpected \"${wanted#!}\""
        else
            grep -qiF -- "$wanted" <<<"$seen" || echo "missing \"$wanted\""
        fi
    done
}
# expect <screen> <seconds> <text>... waits for the texts; a leading ! means the text must not be there.
expect() {
    local screen="$1" deadline=$((SECONDS + $2)) seen left; shift 2
    while :; do
        shot "$screen"; seen="$(/tmp/ocr "screens/$screen.png")"; left="$(missing "$seen" "$@")"
        [ -z "$left" ] || [ $SECONDS -ge $deadline ] && break
        sleep 0.5
    done
    echo "$seen" >> screens/text.txt
    [ -z "$left" ] || { failures+="$(sed "s/^/$screen: /" <<<"$left")"$'\n'; echo "$screen: $left"; }
    sleep 0.7
}
is_full_screen() { curl -s -m 2 "$api/state" | tee -a screens/state.log | grep -q '"power":true'; }
start_app() {
    open "${app:-.build/CineKit.app}"
    for _ in $(seq 60); do curl -s -m 2 "$api/state" >/dev/null && break; sleep 1; done
    sleep 3
    full_screen
}
full_screen() {
    for _ in 1 2 3 4; do
        is_full_screen && break
        press power
        for _ in $(seq 12); do sleep 1; is_full_screen && break; done
    done
    is_full_screen || echo "not in full screen"
    sleep 4
}
finish() {
    crashes="$(ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i cinekit)"
    [ -z "$crashes" ] || failures+="crashed: $crashes"$'\n'
    annotate notice server "$(sort screens/server.log | uniq -c | cut -c1-160)"
    [ -z "$failures" ] && exit 0
    annotate error drive "$failures"; exit 1
}
annotate() { printf '::%s title=%s::%s\n' "$1" "$2" "$(printf '%s' "$3" | sed 's/%/%25/g' | awk '{printf "%s%%0A", $0}')"; }

swiftc -O .github/branch-check/ocr.swift -o /tmp/ocr
swiftc .github/branch-check/display.swift -o /tmp/display && /tmp/display | tee screens/text.txt
# The look the app is meant to have; the runner may come with both reduced.
defaults read com.apple.universalaccess 2>/dev/null | grep -i reduce | tee -a screens/text.txt
for key in reduceMotion reduceTransparency; do defaults write com.apple.universalaccess $key -bool false || echo "no $key"; done
