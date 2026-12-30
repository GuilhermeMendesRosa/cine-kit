# 0026. TV ao vivo por lista M3U

- **Status:** Proposto
- **Data:** 2026-12-30
- **Substitui:** —
- **Substituído por:** —

## Contexto

O usuário quer ver canais de TV abertos na internet no cine-kit, usando listas M3U como as do [iptv-org](https://github.com/iptv-org/iptv). Na lista brasileira de lá são 359 entradas, quase todas HLS (`.m3u8`), 125 delas em `http://` puro e algumas exigindo `Referer` ou `User-Agent` próprios. Muitos canais estão fora do ar em qualquer momento: num teste, 89 dos 238 canais brasileiros não responderam.

Essas listas também trazem retransmissões de canais pagos que provavelmente não são autorizadas, e o repositório do cine-kit é público.

## Decisão

- **Sem lista embutida.** O usuário cola o link em Configurações → TV ao vivo. Uma lista por vez.
- **O card é um app do catálogo**, salvo em `apps.json` com a URL `live-tv:<link da lista>`, como os apps Android com `android-app://` ([0004](0004-apps-android-via-emulador.md)). Ordem, foto, remoção e som de clique valem para ele sem código próprio. Sem lista, não há card.
- **Lista salva no Mac.** O `PlaylistStore` (CineKitCore) baixa a lista com o mesmo `Downloader` do SDK Android ([0018](0018-sdk-android-instalado-pelo-app.md)) e guarda uma cópia em `playlist.m3u`, no Application Support. Os canais abrem dessa cópia e a lista é baixada de novo por trás a cada vez que a TV é aberta. Um download que falha ou vem sem canais mantém a cópia.
- **Parser adaptado** do [apple-tv-player](https://github.com/mikehouse/apple-tv-player) (MIT, commit `d9ad086`), com a licença em `Resources/apple-tv-player-LICENSE.txt`. Fica só o que a tela usa, mais as linhas `#EXTVLCOPT` com `http-referrer` e `http-user-agent`.
- **Player nativo**, `AVPlayer` com `AVPlayerLayer`, sem WebKit. Um canal que falha ou passa 15 s sem imagem é dado como fora do ar. Voltar da pausa pula para o que está passando agora.
- **Foco.** `ChannelsFocus` estende a camada do [0007](0007-camada-de-foco-da-home.md) para as categorias ao lado da grade. No player, ↑ e ↓ trocam de canal dentro da categoria, dando a volta nas pontas.
- **Esc volta um nível**: do player para os canais, dos canais para a home. Segurar Esc vai até a home, como nos outros apps ([0012](0012-controle-unico-com-paridade-de-teclado-e-mouse.md)).
- **Conexões `http://` liberadas** no `Info.plist` com `NSAllowsArbitraryLoads`, porque canais, logos e as próprias listas de provedores costumam vir assim.

## Alternativas consideradas

- **Embutir a lista do iptv-org** — publicaria no repositório links de canais pagos retransmitidos sem autorização.
- **Um store e um card próprios, fora do catálogo** — duplicaria ordem, remoção e persistência.
- **[M3UKit](https://github.com/omaralbeik/M3UKit)** — lê a linha `#EXTVLCOPT` como se fosse o endereço do canal e desloca os seguintes; também seria a primeira dependência externa do pacote.
- **libmpv ou VLCKit** — tocam mais formatos, mas são binários grandes para embutir e assinar, e quase toda a lista é HLS.
- **`NSAllowsArbitraryLoadsForMedia`** — libera só o vídeo; links de lista e logos em `http://` continuariam bloqueados.

## Consequências

- Streams que não são HLS (como `.ts` direto, comum em listas de provedor) aparecem como fora do ar. Esses provedores costumam aceitar `output=m3u8` no link.
- `NSAllowsArbitraryLoads` vale para o app inteiro: uma página ou download em `http://` deixa de ser bloqueado pelo sistema. Os serviços padrão e o SDK Android usam `https://`.
- O link da lista, que em alguns provedores leva usuário e senha, fica em texto puro em `apps.json` e `playlist.m3u`. A tela mostra o link sem a parte da senha.
- Favoritos, busca, guia de programação e mais de uma lista ficam para depois.
