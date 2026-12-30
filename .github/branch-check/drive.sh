#!/bin/bash
# Opens the built app, walks through the live TV screens and checks the text on each one.
. .github/branch-check/lib.sh
python3 .github/branch-check/server.py 2>screens/server.log &
for _ in $(seq 30); do curl -s -m 2 http://127.0.0.1:9911/lista.m3u >/dev/null && break; sleep 1; done
start_app

expect 01-home-without-list 5 "!TV ao vivo"
press up ok; expect 01-settings 8 "Netflix" "Subir"
# The first settings after a launch do not take the keys, on main too.
press back; expect 01-home-again 5 "!Subir"
press up ok; expect 01-settings-again 8 "Netflix" "Subir"
times 8 down
expect 02-settings-empty 5 "Lista de canais" "Cole o link de uma lista M3U"
press ok
expect 03-sheet-empty 5 "Cancelar" "Salvar" "exemplo.com"
type_text "http://neverssl.com/"; press ok
expect 04-sheet-not-a-list 15 "não é uma lista de canais"
erase 24; type_text "ftp://127.0.0.1/x"; expect 04-sheet-scheme 3 "Use um link http ou https"
erase 20; type_text "http://"; expect 04-sheet-host 3 "O link não tem o endereço do site"
erase 10; type_text "http://127.0.0.1:9911/hang.m3u8"; press ok
expect 04-sheet-checking 5 "Verificando"
erase 40; type_text "http://127.0.0.1:9911/nada.m3u"; press ok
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
quit_app() { osascript -e 'quit app "CineKit"'; sleep 3; }
quit_app

# Nothing saved and the server off: the failure, and trying again once it is back.
rm "$support/playlist.m3u"; kill %1; sleep 1
start_app; times 6 right; press ok
expect 26-load-failed 10 "Não foi possível carregar os canais" "Tentar de novo" "Esc para voltar"
python3 .github/branch-check/server.py 2>>screens/server.log &
for _ in $(seq 30); do curl -s -m 2 http://127.0.0.1:9911/lista.m3u >/dev/null && break; sleep 1; done
press ok; expect 26-tried-again 10 "Alfa Rural" "Zeta Escola"
press down; expect 26-tried-again-focus 5 "!Zeta Escola"
quit_app
rm "$support/playlist.m3u"; sed -i '' 's|lista\.m3u|hang.m3u8|' "$support/apps.json"
start_app; times 6 right; press ok
expect 26-loading 6 "Carregando canais"
press back; expect 26-left-loading 5 "!Carregando"
quit_app
sed -i '' 's|hang\.m3u8|lista.m3u|' "$support/apps.json"
python3 - "$support/apps.json" <<'P'
import re, sys
path = sys.argv[1]; text = open(path).read()
new = re.sub(r'live-tv:http:[^"]*lista\.m3u', lambda _: r'live-tv:https:\/\/iptv-org.github.io\/iptv\/countries\/br.m3u', text)
print("link swapped:", new != text); open(path, "w").write(new)
P
start_app; times 6 right; press ok
expect 27-real-list 25 "Todos" "Animação" "Ar livre"
times 10 down; expect 28-real-education 15 "Canal Futura"
sleep 5; press right down; sleep 1; shot 29-real-focus
times 4 down; sleep 3; shot 29-real-scrolled
times 6 up; press down; post theme '{"theme":"light"}'; sleep 2; shot 30-light
press home; expect 30-light-home 6 "!Voltar"
press up ok; expect 31-light-settings 8 "Netflix" "Subir"
post theme '{"theme":"dark"}'
times 9 down; press right right; shot 32-before-remove; press ok
expect 32-remove 5 "Remover TV ao vivo"
press ok; expect 33-removed 6 "Cole o link de uma lista M3U"
press back; expect 34-home-without-card 6 "!TV ao vivo" "!Subir"
[ ! -e "$support/playlist.m3u" ] || failures+="removing kept playlist.m3u"$'\n'
finish
