# ARCANA iOS (SwiftUI nativo)

App 100% SwiftUI do ARCANA. Fala com o backend Rails só pela API JSON `/api/v1`
(contrato em `docs/arcana/api/masa-api-v1-ja.md`).

## Como rodar

1. Abrir `ios-native/ArcanaNative.xcodeproj` no Xcode.
2. Esquema **ArcanaNative**, escolher um simulador de iPhone (iOS 18 ou mais) e rodar.
3. Na tela de login, tocar na linha "テスト用サーバー..." para preencher a conta de teste
   (`demo@arcana.app` / `password`).

Bundle id `com.arcana.native`, então convive com o app Hotwire (`com.arcana.ios`) no mesmo aparelho.

## Servidor de teste x API real

| Config | Endereço | Servidor |
|---|---|---|
| Debug (`Config/Debug.xcconfig`) | `http://localhost:3000` | de teste, dentro do app (`ARCANA_USE_MOCK = YES`) |
| Release (`Config/Release.xcconfig`) | `https://arcana.example.com` (trocar pelo domínio real) | API real |

- O servidor de teste (`Arcana/API/MockServer.swift` + `MockGame.swift`) segue as mesmas regras do
  `game.rb`: HP 2000, custo inicial 3 e máximo 10, mão 5, campo 5, dano = ATK − DEF, 50% do custo de volta
  quando um monstro é destruído, sem ataque no turno 1, CPU em etapas.
- Em Debug, **設定 → 開発者 → テスト用サーバーを使う** liga e desliga o servidor de teste sem recompilar.
  Desligado, o app chama `ARCANA_BASE_URL` (o Rails local do masa, por exemplo).
- Quando a API do masa estiver pronta: desligar a opção, rodar `bin/rails s` e testar o mesmo fluxo.

## Estrutura

```
Arcana/
  App/            ArcanaApp (raiz, abas, tela de batalha), AppState (sessão, regras)
  API/            Models (contrato), ArcanaAPI (protocolo), HTTPClient (Bearer + Keychain),
                  MockServer / MockGame (servidor de teste)
  DesignSystem/   Theme (cores, fontes, raios 4/6/8), Icons (ícones próprios em SVG),
                  Components (botões, painéis, campos), CardViews (carta, carta do campo)
  Features/
    Auth/         Splash, login, cadastro
    Home/         Início
    Cards/        Lista, detalhe, editor (com foto)
    Decks/        Lista, editor, folha de adicionar carta
    Lobby/        Modo de batalha, CPU, sala online com código
    Battle/       BattleViewModel (estado, polling, sequência de efeitos),
                  BattleView (tabuleiro), BattleEffects (golpe, escudo, números, faixa de turno)
    Settings/     Perfil, som, vibração, sair, excluir conta
```

## Batalha

- No turno da CPU o app chama `cpu_step` a cada 1,4 s. Nos outros casos faz `poll` a cada 2 s e só
  baixa o estado inteiro quando a `version` muda.
- Os efeitos saem do `last_event` e da diferença de HP entre dois estados: avanço do atacante, corte,
  número de dano, escudo hexagonal quando o dano é 0, carta quebrando, faixa "あなたのターン".
- Toque na carta da mão: o primeiro seleciona, o segundo joga. Toque no próprio monstro e depois no alvo para atacar.

## Requisitos

Xcode 27 ou mais, Swift 6 (isolamento padrão MainActor), iOS 18 ou mais, só iPhone, modo escuro.
