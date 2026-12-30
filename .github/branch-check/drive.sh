#!/bin/bash
# Opens the built app, drives it through the remote's own API and checks the text on each screen.
set -u
mkdir -p screens
api=http://127.0.0.1:8686/api
failures=""
post() { curl -s -m 5 -X POST -H 'Content-Type: application/json' -d "$2" "$api/$1" >/dev/null; }
press() { for b in "$@"; do post press "{\"button\":\"$b\"}"; sleep 0.35; done; }
times() { for _ in $(seq "$1"); do press "$2"; done; }
type_text() { post text "{\"text\":\"$1\"}"; sleep 0.5; }
shot() { sleep "${2:-1}"; screencapture -x "screens/$1.png"; }
# expect <screen> <text>... ; a leading ! means the text must not be there.
expect() {
    local screen="$1" seen wanted; shift
    seen="$(/tmp/ocr "screens/$screen.png")"
    echo "$seen" | tee -a screens/text.txt
    for wanted in "$@"; do
        if [ "${wanted#!}" != "$wanted" ]; then
            grep -qiF -- "${wanted#!}" <<<"$seen" && failures+="$screen: unexpected \"${wanted#!}\""$'\n'
        else
            grep -qiF -- "$wanted" <<<"$seen" || failures+="$screen: missing \"$wanted\""$'\n'
        fi
    done
}
start_app() { open .build/CineKit.app; for _ in $(seq 40); do curl -s -m 2 "$api/state" >/dev/null && break; sleep 0.5; done; sleep 2; }

swiftc -O .github/branch-check/ocr.swift -o /tmp/ocr
python3 .github/branch-check/server.py 2>screens/server.log &
start_app
press power; sleep 6

shot 01-home-without-list; expect 01-home-without-list "!TV ao vivo"
press up ok; times 8 down
shot 02-settings-empty; expect 02-settings-empty "Lista de canais" "Adicionar lista" "Cole o link de uma lista M3U"
press ok
shot 03-sheet-empty; expect 03-sheet-empty "Cancelar" "Salvar"
type_text "http://neverssl.com/"; press ok
shot 04-sheet-not-a-list 4; expect 04-sheet-not-a-list "não é uma lista de canais"
times 24 delete; type_text "http://127.0.0.1:9911/nada.m3u"; press ok
shot 05-sheet-offline 3; expect 05-sheet-offline "Não foi possível abrir o link"
times 8 delete; type_text "lista.m3u"; shot 06-sheet-right 0; press ok
shot 07-settings-full 3; expect 07-settings-full "6 canais" "Atualizar" "127.0.0.1:9911/lista.m3u"
press back
shot 08-home 1; press down; times 6 right
shot 09-home-card; expect 09-home-card "TV ao vivo"
press ok
shot 10-channels 3; expect 10-channels "Voltar" "Todos" "Ar livre" "Notícias" "Educação" "Alfa Rural" "Beta Morto" "Gama Pendurado" "Zeta Escola" "!720p" "!Not 24"
press down
shot 11-outdoor; expect 11-outdoor "Alfa Rural" "Delta Referer" "!Zeta Escola"
press right ok
shot 12-opening 0; sleep 6
shot 13-playing 0; expect 13-playing "Ar livre, canal 1 de 5" "Epsilon Agente" "Beta Morto"
shot 14-playing-no-banner 6; expect 14-playing-no-banner "!canal 1 de 5"
press ok; shot 15-banner-again; expect 15-banner-again "canal 1 de 5"
press playPause; shot 16-paused; expect 16-paused "Pausado. Aperte Pause para voltar ao vivo"
shot 17-still-paused 20; expect 17-still-paused "Pausado"
press playPause; shot 18-live-again 5; expect 18-live-again "!Pausado"
press down; shot 19-dead 5; expect 19-dead "Não foi possível abrir Beta Morto" "para trocar de canal"
press down; shot 20-hanging 5; expect 20-hanging "Abrindo Gama Pendurado"
shot 21-timed-out 13; expect 21-timed-out "Não foi possível abrir Gama Pendurado"
press down; shot 22-referer 5; expect 22-referer "canal 4 de 5" "!Não foi possível"
press down; shot 23-user-agent 5; expect 23-user-agent "canal 5 de 5" "!Não foi possível"
press down; shot 24-wrapped 5; expect 24-wrapped "canal 1 de 5"
press up up; press back
shot 25-back-to-channels; expect 25-back-to-channels "Delta Referer" "Voltar"
press ok; sleep 3; press home
shot 26-home-from-player; expect 26-home-from-player "TV ao vivo" "!Voltar"

# A second launch reads the saved copy, and the real list fills the screens.
osascript -e 'quit app "CineKit"'; sleep 2
sed -i '' 's|live-tv:http:[^"]*lista.m3u|live-tv:https:\\/\\/iptv-org.github.io\\/iptv\\/countries\\/br.m3u|' ~/Library/Application\ Support/CineKit/apps.json
grep live-tv ~/Library/Application\ Support/CineKit/apps.json >> screens/text.txt
start_app; press power; sleep 6; times 6 right; press ok
shot 27-real-list 12; expect 27-real-list "Todos" "Animação" "Ar livre"
times 9 down; shot 28-real-education 6; expect 28-real-education "Canal Futura"
press right down; shot 29-real-focus 2
post theme '{"theme":"light"}'; shot 30-light 2; expect 30-light "Canal Futura"
press home; press up ok; shot 31-light-settings 1
post theme '{"theme":"dark"}'
times 9 down; press right right ok
shot 32-remove; expect 32-remove "Remover TV ao vivo"
press ok; shot 33-removed; expect 33-removed "Adicionar lista"
press back; shot 34-home-without-card; expect 34-home-without-card "!TV ao vivo"
[ ! -e ~/Library/Application\ Support/CineKit/playlist.m3u ] || failures+="removing kept playlist.m3u"$'\n'

crashes="$(ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i cinekit)"
[ -z "$crashes" ] || failures+="crashed: $crashes"$'\n'
annotate() { printf '::%s title=%s::%s\n' "$1" "$2" "$(printf '%s' "$3" | sed 's/%/%25/g' | awk '{printf "%s%%0A", $0}')"; }
annotate notice screens "$(cat screens/text.txt)"
annotate notice server "$(sort screens/server.log | uniq -c | cut -c1-160)"
if [ -n "$failures" ]; then annotate error drive "$failures"; exit 1; fi
