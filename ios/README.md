# ARCANA iOS

App iOS do ARCANA. É um app nativo em Swift (UIKit + [Hotwire Native](https://native.hotwired.dev/ios)) que mostra as telas do servidor Rails deste repositório com navegação nativa: barra de navegação, voltar por gesto, modais e tela de erro com "Retry". A lógica do jogo continua toda no Rails.

## Requisitos

- Xcode 26 ou mais novo (iOS 17+)
- Servidor Rails rodando (veja abaixo)

## Rodar

1. Na raiz do repositório, suba o servidor:

   ```bash
   docker compose up -d
   docker compose exec web bundle exec rails db:prepare
   ```

2. Abra `ios/Arcana.xcodeproj` no Xcode, escolha um simulador de iPhone e aperte Run (⌘R).

O simulador acessa o Mac por `localhost:3000`. Em um iPhone de verdade, troque o endereço em `Config/Debug.xcconfig` pelo IP do Mac na rede (ex.: `http:/$()/192.168.0.10:3000`).

## Estrutura

| Arquivo | O que faz |
|---|---|
| `Arcana/AppDelegate.swift` | Configura o Hotwire Native (path configuration, user agent, logs em Debug) |
| `Arcana/SceneDelegate.swift` | Cria a janela e o `Navigator` que abre a home do Rails |
| `Arcana/AppConfig.swift` | Lê o endereço do servidor do Info.plist |
| `Arcana/path-configuration.json` | Regras de navegação: `/new`, `/edit` e login abrem como modal; partidas sem "puxar para atualizar" |
| `Config/Debug.xcconfig` / `Release.xcconfig` | Endereço do servidor por ambiente (`ARCANA_BASE_URL`) |
| `Config/Info.plist` | Chaves extras do app (endereço do servidor, rede local liberada, cena) |

## Reconhecer o app no Rails

O user agent do app contém `Hotwire Native iOS` e `ArcanaiOS`. No Rails, `hotwire_native_app?` (do turbo-rails) devolve `true` quando a página é aberta pelo app, então dá para esconder a barra de navegação web ou mudar o layout só no app.

## Próximos passos

- Ícone do app (`Arcana/Assets.xcassets/AppIcon.appiconset`, 1024x1024)
- Definir o Bundle ID final (hoje `com.arcana.ios`) e o time de desenvolvedor para rodar em aparelho
- Endereço de produção em `Config/Release.xcconfig`
- Esconder o cabeçalho web dentro do app e usar o título da página na barra nativa
- Tela de batalha: avaliar componentes nativos (Bridge Components) para gestos e haptics
