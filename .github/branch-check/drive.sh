#!/bin/bash
# Opens the built app, drives it through the remote's own API and checks the text on each screen.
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
    open .build/CineKit.app
    for _ in $(seq 60); do curl -s -m 2 "$api/state" >/dev/null && break; sleep 1; done
    sleep 3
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
python3 .github/branch-check/server.py 2>screens/server.log &
for _ in $(seq 30); do curl -s -m 2 http://127.0.0.1:9911/lista.m3u >/dev/null && break; sleep 1; done
start_app

expect 01-home-without-list 5 "!TV ao vivo"
press up ok; expect 01-settings 8 "Netflix" "Subir"
times 8 down
expect 02-settings-empty 5 "Lista de canais" "Adicionar lista" "Cole o link de uma lista M3U"
press ok
expect 03-sheet-empty 5 "Cancelar" "Salvar" "exemplo.com"
type_text "http://neverssl.com/"; press ok
expect 04-sheet-not-a-list 15 "não é uma lista de canais"
erase 24; type_text "ftp://127.0.0.1/x"; expect 04-sheet-scheme 3 "Use um link http ou https"
erase 20; type_text "http://127.0.0.1:9911/nada.m3u"; press ok
expect 05-sheet-offline 15 "Não foi possível abrir o link"
erase 32; type_text "http://127.0.0.1:9911/lista.m3u"; shot 06-sheet-right; press ok
expect 07-settings-full 15 "6 canais" "Atualizar" "127.0.0.1:9911/lista.m3u" "!Cancelar"
grep -q 07-settings-full <<<"$failures" && finish # Nothing to watch without the list.
press right ok; expect 07-settings-refreshed 5 "6 canais" "Atualizar" "!Atualizando"
press back; expect 08-home 5 "!Subir"
press down; times 6 right
expect 09-home-card 5 "TV ao vivo"
press ok
expect 10-channels 10 "Voltar" "Todos" "Ar livre" "Notícias" "Educação" "Alfa Rural" "Beta Morto" "Gama Pendurado" "Zeta Escola" "!720p" "!Not 24"
press down
expect 11-outdoor 5 "Alfa Rural" "Delta Referer" "!Zeta Escola"
press right; shot 11-outdoor-focus; press ok
shot 12-opening
expect 13-playing 10 "Ar livre, canal 1 de 5" "Epsilon Agente" "Beta Morto" "!Abrindo"
expect 14-playing-no-banner 15 "!canal 1 de 5" "!Não foi possível"
press ok; expect 15-banner-again 4 "canal 1 de 5"
press playPause; expect 16-paused 4 "Pausado. Aperte Pause para voltar ao vivo"
sleep 20; expect 17-still-paused 1 "Pausado" "!Não foi possível"
press playPause; expect 18-live-again 8 "!Pausado" "!Abrindo" "!Não foi possível"
press down; expect 19-dead 10 "Não foi possível abrir Beta Morto" "para trocar de canal"
press down; expect 20-hanging 6 "Abrindo Gama Pendurado"
expect 21-timed-out 25 "Não foi possível abrir Gama Pendurado"
press down; expect 22-referer 5 "canal 4 de 5"
sleep 8; expect 22-referer-playing 1 "!Não foi possível" "!Abrindo"
press down; expect 23-user-agent 5 "canal 5 de 5"
sleep 8; expect 23-user-agent-playing 1 "!Não foi possível" "!Abrindo"
press down; expect 24-wrapped 5 "canal 1 de 5"
press up up back
expect 25-back-to-channels 5 "Delta Referer" "Voltar"
press ok; sleep 3; press home
expect 26-home-from-player 6 "TV ao vivo" "!Voltar"
cp "$support/apps.json" screens/apps.json

# A second launch reads the saved copy, and the real list fills the screens.
osascript -e 'quit app "CineKit"'; sleep 3
python3 - "$support/apps.json" <<'P'
import re, sys
path = sys.argv[1]; text = open(path).read()
new = re.sub(r'live-tv:http:[^"]*lista\.m3u', lambda _: r'live-tv:https:\/\/iptv-org.github.io\/iptv\/countries\/br.m3u', text)
print("link swapped:", new != text); open(path, "w").write(new)
P
start_app; times 6 right; press ok
expect 27-real-list 25 "Todos" "Animação" "Ar livre"
times 9 down; expect 28-real-education 15 "Canal Futura"
sleep 5; press right down; sleep 1; shot 29-real-focus
times 4 down; sleep 3; shot 29-real-scrolled
times 6 up; press down; post theme '{"theme":"light"}'; sleep 2; shot 30-light
press home; expect 30-light-home 6 "!Voltar"
press up ok; expect 31-light-settings 8 "Netflix" "Subir"
post theme '{"theme":"dark"}'
times 9 down; press right right; shot 32-before-remove; press ok
expect 32-remove 5 "Remover TV ao vivo"
press ok; expect 33-removed 6 "Adicionar lista"
press back; expect 34-home-without-card 6 "!TV ao vivo" "!Subir"
[ ! -e "$support/playlist.m3u" ] || failures+="removing kept playlist.m3u"$'\n'
finish
