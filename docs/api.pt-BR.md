# ARCANA JSON API (/api/v1)

API JSON para o app nativo de iOS (SwiftUI). Ela foi **adicionada** em `/api/v1/` sem mudar as rotas, as telas nem o comportamento da versão Web.
As regras de batalha não foram reescritas na API: ela chama os mesmos métodos do model `Game` que a Web usa.

- Versão em japonês: [`docs/api.md`](api.md)
- As requisições também são em JSON (`Content-Type: application/json`). Só a criação de carta com imagem usa `multipart/form-data`.
- As chaves do JSON são snake_case; datas em ISO8601 (UTC).
- As mensagens de erro (`message`) e os textos do log de batalha vêm **em japonês**, iguais aos da Web, prontos para mostrar na tela. Neste documento eles aparecem em japonês com a tradução ao lado quando ajuda.

---

## 1. Fluxo de autenticação

1. Obtenha um token com `POST /api/v1/auth/sign_up` ou `POST /api/v1/auth/sign_in`.
2. Envie `Authorization: Bearer <token>` em todas as requisições seguintes.
3. **Se vier 401** (token expirado, logout feito ou conta apagada), descarte o token e volte para a tela de login.
4. Logout: `DELETE /api/v1/auth/sign_out`. Só esse token é invalidado (os tokens de outros aparelhos continuam valendo).

| Item | Detalhe |
|---|---|
| Validade | **90 dias** a partir da emissão (`ApiToken::TTL`). Não é renovada; quando expirar, faça login de novo |
| Armazenamento | O servidor guarda só o hash SHA-256. O token puro aparece apenas na resposta da emissão |
| Onde guardar no iOS | Recomendado: Keychain |
| Sessão / Cookie | Não são usados (CORS também não é necessário) |

Resposta com token (sign_up = 201, sign_in = 200):

```json
{
  "token": "4dJPKAvFLW3ewDNHuDT6vJWoGCPzDtxi",
  "token_type": "Bearer",
  "expires_at": "2027-03-21T11:00:03Z",
  "user": { "id": 2, "email": "masa@example.com", "username": "masa" }
}
```

---

## 2. Formato de erro

Todos os erros têm este formato:

```json
{ "error": { "code": "not_found", "message": "見つかりません", "details": {} } }
```

| HTTP | code | Quando |
|---|---|---|
| 401 | `unauthorized` | Sem token, token inválido ou expirado (header `WWW-Authenticate: Bearer`) |
| 401 | `invalid_credentials` | E-mail/senha errados no login, ou senha errada ao apagar a conta |
| 404 | `not_found` | Não existe ou não é seu (carta/deck de outra pessoa, partida em que você não participa) |
| 404 | `room_not_found` | Código de sala não encontrado |
| 409 | `cannot_close` | Tentou fechar uma sala que não está em espera, ou não é o anfitrião |
| 409 | `game_not_in_progress` | Ação numa partida que não está em andamento (em espera ou terminada) |
| 409 | `not_your_turn` | Ação fora do seu turno |
| 422 | `validation_failed` | Erro de validação do model. `details.messages` (lista em japonês) e `details.fields` (por campo) |
| 422 | `validation_failed` (`fields.image`) | A imagem da carta foi considerada imprópria pela verificação com IA. A mensagem (em japonês) diz "a imagem pode ter conteúdo impróprio e não pode ser usada; escolha outra imagem" |
| 422 | `parameter_missing` | Falta um parâmetro obrigatório. `details.param` |
| 422 | `parameter_invalid` | Um parâmetro inteiro não é inteiro. `details.param` |
| 422 | `invalid_image` | Imagem que não é JPEG / PNG / HEIC / WebP, ou maior que 5 MB |
| 422 | `already_in_deck` / `deck_full` / `tier_300_limit` | Não dá para adicionar a carta ao deck (mesma mensagem da Web) |
| 422 | `invalid_difficulty` | Dificuldade diferente de `easy` / `mid` / `hard` |
| 422 | `deck_required` / `deck_invalid` | Criar/entrar em sala sem deck / com deck que não cumpre as regras |
| 422 | `own_room` | Tentou entrar na sala que você mesmo criou |
| 422 | `not_cpu_game` | Chamou `cpu_step` numa partida online |
| 503 | `cpu_deck_missing` | Não há deck da CPU no servidor (precisa rodar `rails db:seed`) |

Exemplo de `validation_failed` (a mensagem diz "ATK + DEF precisa ser igual ao tier 200 (atual: 190)"):

```json
{
  "error": {
    "code": "validation_failed",
    "message": "攻撃力と防御力の合計は200族と一致させてください（現在: 190）",
    "details": {
      "messages": ["攻撃力と防御力の合計は200族と一致させてください（現在: 190）"],
      "fields": { "base": ["攻撃力と防御力の合計は200族と一致させてください（現在: 190）"] }
    }
  }
}
```

---

## 3. Endpoints

Todos precisam de `Authorization: Bearer <token>`, exceto os marcados como "não" na coluna Auth.

### 3-1. Autenticação e conta

| Método | Caminho | Auth | Parâmetros | Sucesso | Erros principais |
|---|---|---|---|---|---|
| POST | `/api/v1/auth/sign_up` | não | `email`, `password`, `password_confirmation`, `username`, `device_name` | 201 token | 422 `validation_failed` |
| POST | `/api/v1/auth/sign_in` | não | `email`, `password`, `device_name` | 200 token | 401 `invalid_credentials` |
| DELETE | `/api/v1/auth/sign_out` | sim | nenhum | 204 | 401 |
| GET | `/api/v1/me` | sim | nenhum | 200 `{ "user": { "id", "email", "username", "created_at" } }` | 401 |
| DELETE | `/api/v1/me` | sim | `password` | 204 | 401 `invalid_credentials` |

- Senha de 6 a 128 caracteres (configuração do Devise).
- O `sign_in` não revela se o e-mail existe (sempre a mesma mensagem: 「メールアドレスまたはパスワードが正しくありません」 = "e-mail ou senha incorretos").
- Não é possível fazer login com o usuário da CPU.
- **Apagar conta (`DELETE /api/v1/me`)** existe por causa da diretriz 5.1.1(v) da App Store. Apaga o usuário, cartas, decks, tokens e **todas as partidas em que a pessoa foi anfitriã ou convidada** (elas somem também do histórico do adversário).

### 3-2. Regras

| Método | Caminho | Auth | Sucesso |
|---|---|---|---|
| GET | `/api/v1/rules` | não | 200 |

Devolve as constantes dos models como estão. Leia os números daqui em vez de fixá-los no app iOS.

```json
{
  "card": {
    "tiers": [300, 200, 150, 100],
    "max_cost": 10,
    "max_effect_value": 300,
    "monster_costs": { "100": 1, "150": 2, "200": 3, "300": 5 },
    "effect_targets": { "enemy_monster": "相手モンスター1体", "enemy_all_monster": "相手モンスター全体", "self_monster": "自分のモンスター1体", "enemy_player": "相手プレイヤー（HP）", "self_player": "自分のプレイヤー（HP）" },
    "target_costs": { "enemy_monster": 1, "enemy_all_monster": 2, "self_monster": 0, "enemy_player": 1, "self_player": 0 },
    "effect_actions": { "destroy": "破壊（即死）させる", "damage": "ダメージを与える", "heal": "HPを回復させる", "atk_up": "ATKを上昇させる", "atk_down": "ATKを下降させる", "drain": "ダメージを与え、同じだけ自分のHPを回復する", "draw": "カードを引く", "reattack": "もう一度攻撃できるようにする", "stun": "行動不能にする" },
    "action_costs": { "destroy": 3, "reattack": 2 },
    "value_cost_actions": ["damage", "heal", "atk_up", "atk_down", "drain"],
    "value_cost_step": 50,
    "actions_require_value": ["damage", "heal", "atk_up", "atk_down", "drain", "draw", "stun"],
    "action_targets": { "destroy": ["enemy_monster", "enemy_all_monster", "self_monster"], "damage": ["enemy_monster", "enemy_all_monster", "self_monster", "enemy_player", "self_player"], "heal": ["enemy_monster", "enemy_all_monster", "self_monster", "enemy_player", "self_player"], "atk_up": ["enemy_monster", "enemy_all_monster", "self_monster"], "atk_down": ["enemy_monster", "enemy_all_monster", "self_monster"], "drain": ["enemy_monster", "enemy_player"], "draw": ["self_player"], "reattack": ["self_monster"], "stun": ["enemy_monster", "enemy_all_monster"] },
    "value_cost_extra": { "drain": 1 },
    "count_actions": ["draw", "stun"],
    "max_count": 3,
    "single_target_effects": ["enemy_monster", "self_monster"]
  },
  "deck": { "max_cards": 25, "min_monster": 5, "min_spell": 5, "max_tier_300": 2 },
  "game": { "player_start_hp": 2000, "cpu_start_hp": 2000, "hand_size": 5, "field_limit": 5, "start_cost": 3, "cost_refund_rate": 0.5, "start_mana": 1, "max_mana": 10, "mana_per_kill": 1 },
  "difficulties": [ { "key": "easy", "label": "弱" }, { "key": "mid", "label": "中" }, { "key": "hard", "label": "強" } ]
}
```

Regras para criar cartas (validações do model):
- Monstro: `tier` deve ser um de `tiers`; `attack + defense == tier`, ambos inteiros ≥ 0. Custo = `monster_costs[tier]`.
- Magia: `effect_target` e `effect_action` são obrigatórios. Para efeitos em `actions_require_value`, `effect_value` também é obrigatório (1 a `max_count` para `count_actions` — cartas a comprar ou turnos de paralisia —, 1 a `max_effect_value` para os outros). A **mana** necessária = `target_costs[target] + mana do efeito` (magias são ativadas com mana, não com custo). A mana do efeito, para `value_cost_actions` (dano, cura, subir/baixar ATK, dreno), depende do valor: `floor(max(effect_value - 1, 0) / value_cost_step) + value_cost_extra[action]` (1–50 → 0, 51–100 → 1, … 251–300 → 5; dreno +1); para `count_actions` (comprar, paralisar), é igual a `effect_value`; para os outros, `action_costs[action]`. O `cost` no JSON da carta já vem calculado.

### 3-3. Cartas

Só as suas cartas. Carta de outra pessoa → 404.

| Método | Caminho | Parâmetros | Sucesso | Erros principais |
|---|---|---|---|---|
| GET | `/api/v1/cards` | nenhum | 200 `{ "cards": [carta, ...] }` | |
| GET | `/api/v1/cards/:id` | nenhum | 200 `{ "card": carta }` | 404 |
| POST | `/api/v1/cards` | `card[name]`, `card[card_type]`, `card[tier]`, `card[attack]`, `card[defense]`, `card[effect_target]`, `card[effect_action]`, `card[effect_value]`, `card[image]`, `card[image_x]`, `card[image_y]`, `card[image_zoom]` | 201 `{ "card": carta }` | 422 `validation_failed` / `invalid_image` / `parameter_missing` |
| PATCH | `/api/v1/cards/:id` | os mesmos (só os que mudam) | 200 `{ "card": carta }` | 404, 422 |
| DELETE | `/api/v1/cards/:id` | nenhum | 204 (sai também dos decks) | 404 |
| POST | `/api/v1/cards/:id/duplicate` | nenhum | 201 `{ "card": cópia }` (copia a imagem também) | 404, 422 |

- Sem imagem: JSON (`{ "card": { ... } }`). Com imagem: `multipart/form-data` com `card[image]` (mesmo nome de parâmetro da Web).
- Os alvos permitidos para cada efeito estão em `action_targets`. Outra combinação retorna 422 `validation_failed`.
- Como os efeitos funcionam:
  - `drain` (dreno): causa `effect_value` de dano ao alvo e cura o seu HP no dano causado (num monstro, até o HP restante dele), sem passar do HP inicial.
  - `draw` (comprar): você compra `effect_value` cartas; se o baralho acabar, compra o que der.
  - `reattack` (atacar de novo): volta `attacked` para false num monstro seu; ele pode atacar de novo neste turno.
  - `stun` (paralisar): o monstro do oponente não pode atacar durante `effect_value` turnos do dono. `stunned_turns` no monstro em campo é o que falta; diminui 1 ao fim de cada turno do dono.
- **Parte da imagem a mostrar** (`image_focus`): a imagem original é salva sem mudança; isto diz qual parte mostrar.
  - `x` / `y`: ponto que fica no centro do enquadramento, em % (canto superior esquerdo da imagem = 0, inferior direito = 100; 0 a 100, padrão 50 / 50). Para enviar: `card[image_x]` / `card[image_y]`.
  - `zoom`: ampliação (1 a 3, padrão 1). Para enviar: `card[image_zoom]`.
  - Como desenhar (igual à Web): escale a imagem para cobrir todo o quadro (mantendo a proporção), posicione de modo que o ponto (x%, y%) da imagem fique em (x%, y%) do quadro, e amplie `zoom` vezes em torno desse ponto. Em CSS: `object-fit: cover; object-position: x% y%; transform: scale(zoom); transform-origin: x% y%;`. Os mesmos valores servem para quadros de proporções diferentes.
- Imagem: **JPEG / PNG / HEIC / WebP, até 5 MB**.

JSON da carta:

```json
{
  "id": 12, "name": "炎の竜", "card_type": "monster",
  "tier": 200, "attack": 120, "defense": 80,
  "effect_target": null, "effect_action": null, "effect_value": null,
  "effect_description": null,
  "cost": 3,
  "cost_resource": "cost",
  "image_focus": { "x": 50.0, "y": 50.0, "zoom": 1.0 },
  "image_url": "https://arcana.example.jp/rails/active_storage/blobs/redirect/.../dragon.png",
  "created_at": "2026-12-21T10:00:00Z", "updated_at": "2026-12-21T10:00:00Z"
}
```

- Em magias, `tier` / `attack` / `defense` vêm `null`, e vêm `effect_*` e `effect_description` (ex.: 「相手プレイヤー（HP）に200のダメージを与える」 = "causa 200 de dano ao jogador adversário").
- Sem imagem, `image_url` é `null`. A `image_url` é um link de redirecionamento e pode ser usada direto no `AsyncImage`.

### 3-4. Decks

Só os seus decks.

| Método | Caminho | Parâmetros | Sucesso | Erros principais |
|---|---|---|---|---|
| GET | `/api/v1/decks` | nenhum | 200 `{ "decks": [deck, ...] }` (sem `cards`) | |
| GET | `/api/v1/decks/:id` | nenhum | 200 `{ "deck": deck + cards }` | 404 |
| POST | `/api/v1/decks` | `deck[name]` | 201 | 422 |
| PATCH | `/api/v1/decks/:id` | `deck[name]` | 200 | 404, 422 |
| DELETE | `/api/v1/decks/:id` | nenhum | 204 | 404 |
| POST | `/api/v1/decks/:id/cards/:card_id` | nenhum | 200 `{ "deck": ... }` | 404, 422 `already_in_deck` / `deck_full` / `tier_300_limit` |
| DELETE | `/api/v1/decks/:id/cards/:card_id` | nenhum | 200 `{ "deck": ... }` | 404 |

JSON do deck:

```json
{
  "id": 3, "name": "炎デッキ",
  "total_count": 12, "monster_count": 7, "spell_count": 5, "tier_300_count": 1,
  "valid_for_battle": true,
  "rule_violations": [],
  "card_ids": [12, 15, 18],
  "cards": [ carta, ... ]
}
```

- `rule_violations` lista por que o deck não cumpre as regras de batalha (ex.: `["モンスターが5枚未満です", "魔法が5枚未満です"]` = "menos de 5 monstros", "menos de 5 magias"). Vazio quando `valid_for_battle` é `true`.
- Mensagens ao adicionar carta: 「すでにデッキに入っています」 (já está no deck), 「デッキは25枚までです」 (máximo 25 cartas), 「300族モンスターは2枚までです」 (no máximo 2 monstros tier 300).

### 3-5. Lobby

| Método | Caminho | Parâmetros | Sucesso | Erros principais |
|---|---|---|---|---|
| GET | `/api/v1/games` | nenhum | 200 partidas recentes (terminadas, mais novas primeiro, no máximo 20) | |
| GET | `/api/v1/games/current` | nenhum | 200 `{ "game": estado }` ou `{ "game": null }` | |
| POST | `/api/v1/games` | `deck_id`, `difficulty` (`easy` / `mid` / `hard`) | 201 `{ "game": estado }` (contra a CPU) | 404, 422 `invalid_difficulty`, 503 `cpu_deck_missing` |
| POST | `/api/v1/games/rooms` | `deck_id` | 201 `{ "game": estado (em espera) }` | 422 `deck_required` / `deck_invalid` |
| POST | `/api/v1/games/rooms/join` | `room_code`, `deck_id` | 200 `{ "game": estado }` | 404 `room_not_found`, 422 `own_room` / `deck_required` / `deck_invalid` |
| POST | `/api/v1/games/rooms/random` | `deck_id` | Se achar adversário, 200 `{ "game": estado (em andamento) }`; senão 201 `{ "game": estado (em espera) }` | 422 `deck_required` / `deck_invalid` |
| DELETE | `/api/v1/games/:id` | nenhum | 204 (fecha a sala em espera) | 404, 409 `cannot_close` |

- **Contra a CPU, as regras do deck não são verificadas** (igual à Web hoje). Online, o deck precisa cumprir as regras.
- O `room_code` é procurado sem espaços nas pontas e em maiúsculas, então pode ser enviado em minúsculas.
- A partida aleatória (`rooms/random`) usa a mesma fila da 「ランダムマッチ」 da Web. Jogadores da Web e do iOS também se encontram. Veja "Partida aleatória" em "5. Fluxo da partida".
- `games/current` serve para o aviso "há uma partida em andamento · continuar" da tela inicial (a mais recente em andamento ou em espera).

Item de partida recente (`GET /api/v1/games`):

```json
{ "id": 10, "mode": "cpu", "difficulty": "hard", "opponent_name": "相手プレイヤー", "result": "win", "finished_at": "2026-12-20T09:00:00Z" }
```

- `result` é `"win"` ou `"lose"` (empate não acontece com as regras atuais).
- `opponent_name` segue a tela de batalha da Web: contra a CPU é 「相手プレイヤー」 ("jogador adversário"); online é o nome do adversário.
- `finished_at` é a última atualização da partida.

### 3-6. Batalha

Quem não participa da partida recebe 404. Toda ação com sucesso devolve **200 `{ "game": estado }`**.

| Método | Caminho | Parâmetros | Método do model chamado |
|---|---|---|---|
| GET | `/api/v1/games/:id` | nenhum | só lê o estado |
| GET | `/api/v1/games/:id/poll` | nenhum | verificação leve (abaixo) |
| POST | `/api/v1/games/:id/play_card` | `card_id` | `play_card` (se for magia, igual a `select_spell`) |
| POST | `/api/v1/games/:id/select_spell` | `card_id` | `select_spell` |
| POST | `/api/v1/games/:id/confirm_spell_target` | `target_index` | `confirm_spell_target` |
| POST | `/api/v1/games/:id/cancel_spell` | nenhum | `cancel_spell` |
| POST | `/api/v1/games/:id/select_attacker` | `attacker_index` | `select_attacker` (se o campo adversário estiver vazio, já faz o ataque direto) |
| POST | `/api/v1/games/:id/confirm_attack_target` | `target_index` | `confirm_attack_target` |
| POST | `/api/v1/games/:id/cancel_attack` | nenhum | `cancel_attack` |
| POST | `/api/v1/games/:id/attack` | `attacker_index`, `target_index` (opcional) | `attack` |
| POST | `/api/v1/games/:id/end_turn` | nenhum | `end_turn` |
| POST | `/api/v1/games/:id/cpu_step` | nenhum | `cpu_step` (só contra a CPU) |
| POST | `/api/v1/games/:id/surrender` | nenhum | `surrender` (pode ser no turno do adversário) |

O servidor verifica, nesta ordem, antes da ação:
1. É participante? → senão 404 `not_found`
2. Se for `cpu_step`: é partida contra a CPU? → senão 422 `not_cpu_game`
3. A partida está em andamento? → senão 409 `game_not_in_progress`
4. É o seu turno? (exceto `cpu_step` e `surrender`) → senão 409 `not_your_turn`
5. Parâmetros inteiros obrigatórios → se faltar, 422 `parameter_missing`; se não for inteiro, 422 `parameter_invalid`

**Jogadas que não seguem as regras (custo insuficiente, campo cheio, monstro que já atacou etc.) não dão erro: voltam 200.** O model não faz nada ou deixa uma linha de log visível só para você (ex.: 「コストが足りません（必要 3 / 現在 2）」 = "custo insuficiente (precisa 3 / atual 2)"; 「マナが足りません（必要 2 / 現在 1）」 = "mana insuficiente (precisa 2 / atual 1)"). No iOS, mostre a última linha de `log` que voltar.

Resposta do `poll`:

```json
{ "version": "2026-12-21T10:00:00.123456Z", "status": "in_progress", "is_my_turn": true, "cpu_turn": false }
```

---

## 4. JSON do estado da partida (`game`)

Tudo é visto do ponto de vista de quem está olhando. Os lados internos `player` / `cpu` nunca aparecem; viram `me` (eu) e `opponent` (adversário).

```json
{
  "id": 10,
  "mode": "cpu",
  "difficulty": "easy",
  "status": "in_progress",
  "version": "2026-12-21T10:00:00.123456Z",
  "room_code": null,
  "matchmaking": false,
  "turn_count": 4,
  "is_my_turn": true,
  "can_attack_this_turn": true,
  "cpu_turn": false,
  "winner": null,
  "me": {
    "name": "あなた",
    "avatar_label": "ma",
    "hp": 1650, "max_hp": 2000,
    "cost": 5, "max_cost": 10, "mana": 3, "max_mana": 10,
    "deck_count": 14, "hand_count": 5,
    "hand": [
      { "card": { "id": 21, "name": "スライム", "...": "JSON da carta" }, "playable": true, "action": "play_card" }
    ],
    "field": [
      { "index": 0, "card": { "...": "JSON da carta" }, "current_hp": 150, "max_hp": 200,
        "atk": 140, "base_atk": 120, "def": 80, "attacked": false, "stunned_turns": 0 }
    ]
  },
  "opponent": {
    "name": "相手プレイヤー",
    "avatar_label": "CPU",
    "hp": 1200, "max_hp": 2000,
    "cost": 4, "max_cost": 10, "mana": 6, "max_mana": 10,
    "deck_count": 13, "hand_count": 4,
    "field": [ { "index": 0, "...": "mesmo formato" } ]
  },
  "pending": { "spell": null, "spell_target": null, "attacker_index": null },
  "last_event": { "type": "attack", "actor": "opponent", "index": 0, "target": 1 },
  "log": ["あなたのターンです", "相手の炎の竜がスライムを攻撃！ 40ダメージ！"]
}
```

| Campo | Descrição |
|---|---|
| `version` | Muda sempre que o tabuleiro muda (igual ao poll da Web). Compare com o `poll` e só busque o estado de novo quando mudar |
| `room_code` | Só para o anfitrião, enquanto a sala está em espera. Senão `null` (salas de partida aleatória não têm código, então é sempre `null`) |
| `matchmaking` | `true` só enquanto procura adversário na partida aleatória (em espera). Vira `false` quando a partida começa |
| `is_my_turn` | Partida em andamento e é o seu turno |
| `can_attack_this_turn` | `turn_count != 1` (no 1º turno de quem começa não se pode atacar) |
| `cpu_turn` | `true` quando é o turno da CPU. Nesse período o iOS chama `cpu_step` |
| `winner` | Só quando termina: `"me"` ou `"opponent"`. Senão `null` |
| `me.name` / `opponent.name` | Iguais à tela de batalha da Web. Contra a CPU: 「あなた」 (você) e 「相手プレイヤー」 (jogador adversário); online: 「nome（あなた）」 e o nome do adversário |
| `hand[].playable` | `true` quando é seu turno, não há magia/ataque pendente e o custo (para magias, a mana) cabe (mesma condição do botão na Web) |
| `mana` / `max_mana` | Mana, usada para magias. Começa em 1, +1 a cada turno seu e +1 para quem destruir um monstro (por ataque ou magia). Máximo 10 |
| `cost_resource` da carta | `"cost"` (monstro: invocar gasta custo) ou `"mana"` (magia: ativar gasta mana). A quantidade é `cost` |
| `hand[].action` | Endpoint a chamar ao tocar: monstro → `play_card`, magia → `select_spell` |
| `field[].atk` | ATK atual (`base_atk` + efeitos de magia). `max_hp` é o tier da carta |
| `field[].attacked` | Se já atacou neste turno |
| `pending.spell` | Magia esperando a escolha do alvo (só no seu turno) |
| `pending.spell_target` | `"opponent"`: escolher no campo adversário; `"me"`: no seu campo → `confirm_spell_target` |
| `pending.attacker_index` | Seu monstro esperando a escolha do alvo de ataque → `confirm_attack_target` |
| `last_event` | Último evento para animação (abaixo). `null` se não houver |
| `log` | Log para quem está olhando (até 30 linhas, da mais antiga para a mais nova). O nome da carta que o adversário comprou fica oculto |

Numa sala em espera ainda não há tabuleiro: `me` / `opponent` / `last_event` vêm `null` e `log` vem `[]`.

### Como usar `last_event` (animações)

| `type` | Significado | `index` | `target` |
|---|---|---|---|
| `summon` | Invocação | Posição do monstro invocado no campo de `actor` | — |
| `attack` | Ataque a um monstro | Posição do monstro atacante no campo de `actor` | Posição no campo do lado oposto ao `actor`. **`null` se o monstro foi destruído** |
| `direct` | Ataque direto ao jogador | Posição do monstro atacante no campo de `actor` | — |

- Se `actor` é `"opponent"` e `type` é `attack`, `target` é uma posição **no seu campo**.
- Toque a animação de um `last_event` só uma vez por `version` (o `poll` pode trazer o mesmo tabuleiro várias vezes).

---

## 5. Fluxo da partida

### Contra a CPU

1. Comece com `POST /api/v1/games` (`deck_id`, `difficulty`). Quem começa é sorteado.
2. Seu turno (`is_my_turn: true`): `play_card`, `select_spell` → `confirm_spell_target`, `select_attacker` → `confirm_attack_target` etc. e, no fim, `end_turn`.
3. Turno da CPU (`cpu_turn: true`): chame **`POST cpu_step` a cada ~1,4 s** (mesmo ritmo da Web). Cada chamada avança uma jogada da CPU; toque a animação de `last_event` a cada vez. Quando `cpu_turn` virar `false`, é o seu turno.
4. Quando `status` for `finished`, veja `winner` e mostre a tela de vitória/derrota.

### Online

1. Anfitrião: `POST /api/v1/games/rooms` → mostra o `room_code` e espera (`status: "waiting"`).
2. O anfitrião chama **`GET poll` a cada 2 s**. Quando o convidado entra, `status` vira `in_progress`.
3. Convidado: `POST /api/v1/games/rooms/join` (`room_code`, `deck_id`).
4. Durante a partida, os dois chamam `poll` a cada 2 s e **só quando `version` mudar** buscam `GET /api/v1/games/:id`.
5. As jogadas no seu turno são iguais às do modo CPU. No turno do adversário, só `poll`.
6. Para desistir da sala durante a espera: `DELETE /api/v1/games/:id`.
7. Se o app for fechado, ao abrir de novo `GET /api/v1/games/current` devolve a partida para continuar.

### Partida aleatória (contra um desconhecido)

1. `POST /api/v1/games/rooms/random` (`deck_id`).
   - **200**: havia alguém esperando e a partida já começou (`status: "in_progress"`). Vá para a tela de batalha.
   - **201**: ninguém esperando, então foi criada uma sala sua (`status: "waiting"`, `matchmaking: true`). Mostre a tela 「対戦相手を探しています」 ("procurando adversário").
2. Enquanto espera, chame **`GET poll` a cada 2 s**. Quando alguém entrar, `status` vira `in_progress`.
   - **Se o `poll` parar, depois de 20 s a sala deixa de ser encontrada** (para ninguém cair numa sala de quem fechou a tela). Quando o app voltar do segundo plano, chame `rooms/random` de novo ou retome o `poll`.
3. Para desistir: `DELETE /api/v1/games/:id` (igual a fechar a sala).
4. Se você já estiver esperando e chamar `rooms/random` de novo, não é criada outra sala: volta a mesma (com o `deck_id` desta chamada).
5. Se dois jogadores chamarem ao mesmo tempo, um cria a sala e o outro entra nela (os dois nunca ficam esperando para sempre).

---

## 6. O que nunca é enviado (anti-trapaça)

O JSON do estado da partida (`GameStateSerializer`) **nunca** inclui:

- **O conteúdo da mão do adversário** (só a quantidade, `hand_count`)
- **O conteúdo e a ordem dos baralhos dos dois lados** (só a quantidade, `deck_count`)
- **A coluna `state` em si** nem o log cru. O log é montado para quem está olhando, com o nome da carta comprada pelo adversário oculto (「相手はカードをドローした」 = "o adversário comprou uma carta").
- **O `pending` durante o turno do adversário** (revelaria a magia que ele escolheu da mão). No turno do adversário, tudo em `pending` vem `null`.
- **O código da sala** (para quem não é o anfitrião em espera)

Quem não participa da partida recebe 404, e a existência da partida fica oculta.

---

## 7. Exemplos com curl

```bash
BASE=http://localhost:3000/api/v1
```

Criar conta e guardar o token:

```bash
TOKEN=$(curl -s -X POST $BASE/auth/sign_up -H 'Content-Type: application/json' -d '{"email":"test@example.com","password":"password","password_confirmation":"password","username":"test","device_name":"curl"}' | ruby -rjson -e 'puts JSON.parse(STDIN.read)["token"]')
```

Meus dados:

```bash
curl -s $BASE/me -H "Authorization: Bearer $TOKEN"
```

Criar um monstro (JSON):

```bash
curl -s -X POST $BASE/cards -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"card":{"name":"炎の竜","card_type":"monster","tier":200,"attack":120,"defense":80}}'
```

Criar carta com imagem (multipart):

```bash
curl -s -X POST $BASE/cards -H "Authorization: Bearer $TOKEN" -F 'card[name]=氷の騎士' -F 'card[card_type]=monster' -F 'card[tier]=150' -F 'card[attack]=90' -F 'card[defense]=60' -F 'card[image]=@knight.png;type=image/png'
```

Criar deck e adicionar carta:

```bash
curl -s -X POST $BASE/decks -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"deck":{"name":"炎デッキ"}}'
```

```bash
curl -s -X POST $BASE/decks/3/cards/12 -H "Authorization: Bearer $TOKEN"
```

Começar contra a CPU, jogar uma carta e terminar o turno:

```bash
curl -s -X POST $BASE/games -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"deck_id":3,"difficulty":"easy"}'
```

```bash
curl -s -X POST $BASE/games/10/play_card -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"card_id":12}'
```

```bash
curl -s -X POST $BASE/games/10/end_turn -H "Authorization: Bearer $TOKEN"
```

```bash
curl -s -X POST $BASE/games/10/cpu_step -H "Authorization: Bearer $TOKEN"
```

Entrar numa sala online:

```bash
curl -s -X POST $BASE/games/rooms/join -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"room_code":"ab3k","deck_id":3}'
```

Logout:

```bash
curl -s -X DELETE $BASE/auth/sign_out -H "Authorization: Bearer $TOKEN"
```

---

## 8. Configuração do servidor (para quem opera)

| Item | Detalhe |
|---|---|
| Migração | `bundle exec rails db:migrate` (cria a tabela `api_tokens`) |
| Decks da CPU | `bundle exec rails db:seed` (sem isso, a partida contra a CPU dá 503) |
| `APP_HOST` | Host das URLs de imagem. Ex.: `arcana.example.jp` (vira `https`); em desenvolvimento dá para incluir o esquema, como `http://localhost:3000`. Sem ele, usa o host da requisição |
| `config.assume_ssl` | Ative em `production.rb` se rodar atrás de um proxy reverso que termina o SSL (evita URLs de imagem com `http://`). Não foi alterado neste trabalho |
| Armazenamento de imagens | Em produção hoje é o disco local. Se o servidor for recriado, as imagens somem; vale considerar migrar para S3 ou similar |
| Limite de requisições | Ainda não há. Recomendado colocar `rack-attack` contra força bruta no login antes de publicar |
