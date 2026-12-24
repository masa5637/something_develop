# ARCANA JSON API（/api/v1）

iOS ネイティブアプリ（SwiftUI）用の JSON API です。Web 版のルート・画面・動作は変えずに `/api/v1/` の下に追加しています。
対戦ルールは API 側には書かず、Web と同じ `Game` モデルのメソッドを呼んでいます。

- ポルトガル語版: [`docs/api.pt-BR.md`](api.pt-BR.md)
- リクエストも JSON で送ります（`Content-Type: application/json`）。画像付きのカードだけ `multipart/form-data`。
- JSON のキーは snake_case、日時は ISO8601（UTC）。

---

## 1. 認証の流れ

1. `POST /api/v1/auth/sign_up` か `POST /api/v1/auth/sign_in` でトークンを受け取る。
2. 以後のリクエストすべてに `Authorization: Bearer <token>` を付ける。
3. **401 が返ったら**（期限切れ・ログアウト済み・退会済み）トークンを捨ててログイン画面に戻す。
4. ログアウトは `DELETE /api/v1/auth/sign_out`。そのトークンだけが無効になる（他の端末のトークンはそのまま）。

| 項目 | 内容 |
|---|---|
| 有効期限 | 発行から **90 日**（`ApiToken::TTL`）。延長はしないので、期限が切れたら再ログイン |
| 保存 | サーバーには SHA-256 のハッシュだけを保存。生のトークンは発行時のレスポンスにしか出ない |
| iOS 側の保存場所 | Keychain を推奨 |
| セッション / Cookie | 使わない（CORS も不要） |

トークンのレスポンス（sign_up は 201、sign_in は 200）:

```json
{
  "token": "4dJPKAvFLW3ewDNHuDT6vJWoGCPzDtxi",
  "token_type": "Bearer",
  "expires_at": "2027-03-21T11:00:03Z",
  "user": { "id": 2, "email": "masa@example.com", "username": "masa" }
}
```

---

## 2. エラーの形式

エラーはすべて次の形式です。`message` はそのまま画面に出せる日本語です。

```json
{ "error": { "code": "not_found", "message": "見つかりません", "details": {} } }
```

| HTTP | code | いつ |
|---|---|---|
| 401 | `unauthorized` | トークンがない・不正・期限切れ（ヘッダー `WWW-Authenticate: Bearer`） |
| 401 | `invalid_credentials` | ログインのメール・パスワード違い / 退会時のパスワード違い |
| 404 | `not_found` | 存在しない、または自分のものではない（他人のカード・デッキ、参加していない対戦） |
| 404 | `room_not_found` | ルームコードが見つからない |
| 409 | `cannot_close` | 待機中ではない部屋、またはホスト以外が部屋を閉じようとした |
| 409 | `game_not_in_progress` | 対戦中ではない（待機中・終了済み）のに操作した |
| 409 | `not_your_turn` | 自分の手番ではないのに操作した |
| 422 | `validation_failed` | モデルのバリデーションエラー。`details.messages`（日本語の配列）、`details.fields`（項目ごと） |
| 422 | `validation_failed`（`fields.image`） | カード画像が AI 判定で不適切とされた。メッセージ例「画像に不適切な内容が含まれている可能性があるため使えません。別の画像を選んでください」 |
| 422 | `parameter_missing` | 必須パラメータがない。`details.param` |
| 422 | `parameter_invalid` | 整数のパラメータが整数ではない。`details.param` |
| 422 | `invalid_image` | 画像が JPEG / PNG / HEIC / WebP 以外、または 5MB 超 |
| 422 | `already_in_deck` / `deck_full` / `tier_300_limit` | デッキにカードを追加できない（文言は Web と同じ） |
| 422 | `invalid_difficulty` | 難易度が `easy` / `mid` / `hard` 以外 |
| 422 | `deck_required` / `deck_invalid` | 部屋の作成・参加でデッキがない / 対戦ルールを満たさない |
| 422 | `own_room` | 自分で作った部屋に参加しようとした |
| 422 | `not_cpu_game` | オンライン戦で `cpu_step` を呼んだ |
| 503 | `cpu_deck_missing` | サーバーに CPU のデッキがない（`rails db:seed` が必要） |

`validation_failed` の例:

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

## 3. エンドポイント一覧

「認証」が「不要」のもの以外は `Authorization: Bearer <token>` が必要です。

### 3-1. 認証・アカウント

| メソッド | パス | 認証 | パラメータ | 成功 | 主なエラー |
|---|---|---|---|---|---|
| POST | `/api/v1/auth/sign_up` | 不要 | `email`, `password`, `password_confirmation`, `username`, `device_name` | 201 トークン | 422 `validation_failed` |
| POST | `/api/v1/auth/sign_in` | 不要 | `email`, `password`, `device_name` | 200 トークン | 401 `invalid_credentials` |
| DELETE | `/api/v1/auth/sign_out` | 必要 | なし | 204 | 401 |
| GET | `/api/v1/me` | 必要 | なし | 200 `{ "user": { "id", "email", "username", "created_at" } }` | 401 |
| DELETE | `/api/v1/me` | 必要 | `password` | 204 | 401 `invalid_credentials` |

- パスワードは 6〜128 文字（Devise の設定どおり）。
- `sign_in` はメールが存在するかどうかを区別しません（同じメッセージ「メールアドレスまたはパスワードが正しくありません」）。
- CPU 用ユーザーではログインできません。
- **退会（`DELETE /api/v1/me`）** は App Store ガイドライン 5.1.1(v) のためのものです。ユーザー、カード、デッキ、トークンに加えて、**この人がホストまたはゲストのゲームをすべて削除**します（相手側の対戦履歴からも消えます）。

### 3-2. ルール

| メソッド | パス | 認証 | 成功 |
|---|---|---|---|
| GET | `/api/v1/rules` | 不要 | 200 |

モデルの定数をそのまま返します。iOS 側に数値を直書きせず、ここから読んでください。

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

カードの作り方のルール（モデルのバリデーション）:
- モンスター: `tier` は `tiers` のどれか。`attack + defense == tier`、どちらも 0 以上の整数。コストは `monster_costs[tier]`。
- 魔法: `effect_target` と `effect_action` が必須。`actions_require_value` に入っている効果は `effect_value` も必須（`count_actions` のドロー枚数・行動不能ターン数は 1〜`max_count`、それ以外は 1〜`max_effect_value`）。必要な**マナ**は `target_costs[target] + 効果のマナ`（魔法はコストではなくマナで発動する）。効果のマナは、`value_cost_actions`（ダメージ・回復・ATK上昇・下降・吸収）なら数値で決まり `floor(max(effect_value - 1, 0) / value_cost_step) + value_cost_extra[action]`（1〜50 は 0、51〜100 は 1、… 251〜300 は 5。吸収はさらに +1）、`count_actions`（ドロー・行動不能）なら `effect_value`（枚数・ターン数）と同じ、それ以外は `action_costs[action]`。カードの JSON の `cost` はこの計算済みの値。

### 3-3. カード

自分のカードだけを扱います。他人のカードは 404。

| メソッド | パス | パラメータ | 成功 | 主なエラー |
|---|---|---|---|---|
| GET | `/api/v1/cards` | なし | 200 `{ "cards": [カード, ...] }` | |
| GET | `/api/v1/cards/:id` | なし | 200 `{ "card": カード }` | 404 |
| POST | `/api/v1/cards` | `card[name]`, `card[card_type]`, `card[tier]`, `card[attack]`, `card[defense]`, `card[effect_target]`, `card[effect_action]`, `card[effect_value]`, `card[image]`, `card[image_x]`, `card[image_y]`, `card[image_zoom]` | 201 `{ "card": カード }` | 422 `validation_failed` / `invalid_image` / `parameter_missing` |
| PATCH | `/api/v1/cards/:id` | 同上（変える項目だけで可） | 200 `{ "card": カード }` | 404, 422 |
| DELETE | `/api/v1/cards/:id` | なし | 204（デッキからも消える） | 404 |
| POST | `/api/v1/cards/:id/duplicate` | なし | 201 `{ "card": コピー }`（画像もコピー） | 404, 422 |

- 画像なしなら JSON（`{ "card": { ... } }`）、画像ありなら `multipart/form-data` で `card[image]` を送ります（Web と同じパラメータ名）。
- 効果ごとに選べる対象は `action_targets` のとおりです。それ以外の組み合わせを送ると 422 `validation_failed` です。
- 効果の動き:
  - `drain`（吸収）: 対象に `effect_value` のダメージを与え、与えたダメージ（モンスターなら残り HP まで）だけ自分の HP を回復（上限は開始時の HP）。
  - `draw`（ドロー）: 自分が `effect_value` 枚引く。山札が足りなければ引けるだけ。
  - `reattack`（再行動）: 自分のモンスター1体の `attacked` を false に戻し、このターンもう一度攻撃できる。
  - `stun`（行動不能）: 相手のモンスターが、持ち主のターンを `effect_value` 回分攻撃できない。場のモンスターの `stunned_turns` が残りのターン数で、持ち主のターンが終わるたびに 1 減る。
- **画像の映す部分**（`image_focus`）: 元の画像はそのまま保存し、表示のときにどこを映すかを持ちます。
  - `x` / `y`: 枠の中心に合わせたい点。画像の左上を 0、右下を 100 とした %（0〜100、初期値 50 / 50）。送るときは `card[image_x]` / `card[image_y]`。
  - `zoom`: 拡大率（1〜3、初期値 1）。送るときは `card[image_zoom]`。
  - 表示のしかた（Web と同じ）: 画像を枠いっぱいに覆うように縮小・拡大し（アスペクト比は保つ）、画像の (x%, y%) の点が枠の (x%, y%) の位置に来るように置き、その点を中心に `zoom` 倍する。CSS なら `object-fit: cover; object-position: x% y%; transform: scale(zoom); transform-origin: x% y%;`。枠の縦横比が画面ごとに違っても同じ値で使えます。
- 画像は **JPEG / PNG / HEIC / WebP、5MB まで**。

カードの JSON:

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

- 魔法カードは `tier` / `attack` / `defense` が `null` で、`effect_*` と `effect_description`（例「相手プレイヤー（HP）に200のダメージを与える」）が入ります。
- 画像がなければ `image_url` は `null`。`image_url` はリダイレクト用の URL なので、そのまま `AsyncImage` などで読めます。

### 3-4. デッキ

自分のデッキだけを扱います。

| メソッド | パス | パラメータ | 成功 | 主なエラー |
|---|---|---|---|---|
| GET | `/api/v1/decks` | なし | 200 `{ "decks": [デッキ, ...] }`（`cards` なし） | |
| GET | `/api/v1/decks/:id` | なし | 200 `{ "deck": デッキ + cards }` | 404 |
| POST | `/api/v1/decks` | `deck[name]` | 201 | 422 |
| PATCH | `/api/v1/decks/:id` | `deck[name]` | 200 | 404, 422 |
| DELETE | `/api/v1/decks/:id` | なし | 204 | 404 |
| POST | `/api/v1/decks/:id/cards/:card_id` | なし | 200 `{ "deck": ... }` | 404, 422 `already_in_deck` / `deck_full` / `tier_300_limit` |
| DELETE | `/api/v1/decks/:id/cards/:card_id` | なし | 200 `{ "deck": ... }` | 404 |

デッキの JSON:

```json
{
  "id": 3, "name": "炎デッキ",
  "total_count": 12, "monster_count": 7, "spell_count": 5, "tier_300_count": 1,
  "valid_for_battle": true,
  "rule_violations": [],
  "card_ids": [12, 15, 18],
  "cards": [ カード, ... ]
}
```

- `rule_violations` は対戦ルールを満たさない理由（例 `["モンスターが5枚未満です", "魔法が5枚未満です"]`）。`valid_for_battle` が `true` なら空です。
- カード追加のエラー文言: 「すでにデッキに入っています」「デッキは25枚までです」「300族モンスターは2枚までです」。

### 3-5. ロビー

| メソッド | パス | パラメータ | 成功 | 主なエラー |
|---|---|---|---|---|
| GET | `/api/v1/games` | なし | 200 最近の対戦（終了したもの、新しい順に最大 20 件） | |
| GET | `/api/v1/games/current` | なし | 200 `{ "game": 対戦状態 }` か `{ "game": null }` | |
| POST | `/api/v1/games` | `deck_id`, `difficulty`（`easy` / `mid` / `hard`） | 201 `{ "game": 対戦状態 }`（CPU 戦） | 404, 422 `invalid_difficulty`, 503 `cpu_deck_missing` |
| POST | `/api/v1/games/rooms` | `deck_id` | 201 `{ "game": 対戦状態（待機中） }` | 422 `deck_required` / `deck_invalid` |
| POST | `/api/v1/games/rooms/join` | `room_code`, `deck_id` | 200 `{ "game": 対戦状態 }` | 404 `room_not_found`, 422 `own_room` / `deck_required` / `deck_invalid` |
| POST | `/api/v1/games/rooms/random` | `deck_id` | 相手が見つかれば 200 `{ "game": 対戦状態（対戦中） }`、いなければ 201 `{ "game": 対戦状態（待機中） }` | 422 `deck_required` / `deck_invalid` |
| DELETE | `/api/v1/games/:id` | なし | 204（待機中の部屋を閉じる） | 404, 409 `cannot_close` |

- **CPU 戦はデッキの対戦ルールをチェックしません**（今の Web と同じ動作）。オンライン戦はルールを満たすデッキが必要です。
- `room_code` は前後の空白を除いて大文字にしてから探すので、小文字で送っても大丈夫です。
- ランダムマッチ（`rooms/random`）は Web の「ランダムマッチ」と同じ順番待ちです。Web と iOS の人同士でもマッチします。詳しくは「5. 対戦の流れ」の「ランダムマッチ」を見てください。
- `games/current` はホーム画面の「対戦中のゲームがあります・再開する」用です（進行中か待機中の最新 1 件）。

最近の対戦（`GET /api/v1/games`）の要素:

```json
{ "id": 10, "mode": "cpu", "difficulty": "hard", "opponent_name": "相手プレイヤー", "result": "win", "finished_at": "2026-12-20T09:00:00Z" }
```

- `result` は `"win"` か `"lose"`（今のルールでは引き分けは起きません）。
- `opponent_name` は Web の対戦画面と同じ表示です（CPU 戦は「相手プレイヤー」、オンラインは相手の名前）。
- `finished_at` は対戦の最終更新日時です。

### 3-6. 対戦

参加者（ホストかゲスト）以外は 404 です。操作の成功時はすべて **200 `{ "game": 対戦状態 }`** を返します。

| メソッド | パス | パラメータ | 呼ぶモデルのメソッド |
|---|---|---|---|
| GET | `/api/v1/games/:id` | なし | 状態の取得のみ |
| GET | `/api/v1/games/:id/poll` | なし | 軽い確認（下記） |
| POST | `/api/v1/games/:id/play_card` | `card_id` | `play_card`（魔法なら `select_spell` と同じ） |
| POST | `/api/v1/games/:id/select_spell` | `card_id` | `select_spell` |
| POST | `/api/v1/games/:id/confirm_spell_target` | `target_index` | `confirm_spell_target` |
| POST | `/api/v1/games/:id/cancel_spell` | なし | `cancel_spell` |
| POST | `/api/v1/games/:id/select_attacker` | `attacker_index` | `select_attacker`（相手の場が空なら直接攻撃まで進む） |
| POST | `/api/v1/games/:id/confirm_attack_target` | `target_index` | `confirm_attack_target` |
| POST | `/api/v1/games/:id/cancel_attack` | なし | `cancel_attack` |
| POST | `/api/v1/games/:id/attack` | `attacker_index`、`target_index`（任意） | `attack` |
| POST | `/api/v1/games/:id/end_turn` | なし | `end_turn` |
| POST | `/api/v1/games/:id/cpu_step` | なし | `cpu_step`（CPU 戦のみ） |
| POST | `/api/v1/games/:id/surrender` | なし | `surrender`（相手の手番でも可） |

操作の前にサーバーが確認すること（この順番）:
1. 参加者か → 違えば 404 `not_found`
2. `cpu_step` ならCPU 戦か → 違えば 422 `not_cpu_game`
3. 対戦中か → 違えば 409 `game_not_in_progress`
4. 自分の手番か（`cpu_step` と `surrender` 以外） → 違えば 409 `not_your_turn`
5. 必須の整数パラメータ → なければ 422 `parameter_missing`、整数でなければ 422 `parameter_invalid`

**ルールに合わない操作（コスト不足、場がいっぱい、攻撃済みのモンスターなど）は、エラーではなく 200 で返ります。** モデルが何もしないか、本人だけに見えるログ（例「コストが足りません（必要 3 / 現在 2）」「マナが足りません（必要 2 / 現在 1）」）を残すので、iOS 側は返ってきた `log` の最後の行を表示してください。

`poll` の応答:

```json
{ "version": "2026-12-21T10:00:00.123456Z", "status": "in_progress", "is_my_turn": true, "cpu_turn": false }
```

---

## 4. 対戦状態（`game`）の JSON

すべて「見ている人」から見た形です。内部の `player` / `cpu` は出さず、`me` / `opponent` に変換しています。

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
      { "card": { "id": 21, "name": "スライム", "...": "カードの JSON" }, "playable": true, "action": "play_card" }
    ],
    "field": [
      { "index": 0, "card": { "...": "カードの JSON" }, "current_hp": 150, "max_hp": 200,
        "atk": 140, "base_atk": 120, "def": 80, "attacked": false, "stunned_turns": 0 }
    ]
  },
  "opponent": {
    "name": "相手プレイヤー",
    "avatar_label": "CPU",
    "hp": 1200, "max_hp": 2000,
    "cost": 4, "max_cost": 10, "mana": 6, "max_mana": 10,
    "deck_count": 13, "hand_count": 4,
    "field": [ { "index": 0, "...": "同じ形式" } ]
  },
  "pending": { "spell": null, "spell_target": null, "attacker_index": null },
  "last_event": { "type": "attack", "actor": "opponent", "index": 0, "target": 1 },
  "log": ["あなたのターンです", "相手の炎の竜がスライムを攻撃！ 40ダメージ！"]
}
```

| 項目 | 説明 |
|---|---|
| `version` | 盤面が変わるたびに変わる値（Web の poll と同じ）。`poll` と比べて、変わった時だけ取り直す |
| `room_code` | 待機中の部屋のホストにだけ入る。それ以外は `null`（ランダムマッチの部屋にはコードがないので、いつも `null`） |
| `matchmaking` | ランダムマッチで相手を探している間（待機中）だけ `true`。対戦が始まると `false` |
| `is_my_turn` | 対戦中かつ自分の手番 |
| `can_attack_this_turn` | `turn_count != 1`（先攻の 1 ターン目は攻撃できない） |
| `cpu_turn` | CPU 戦で CPU の手番の時 `true`。この間 iOS は `cpu_step` を呼ぶ |
| `winner` | 終了した時だけ `"me"` か `"opponent"`、それ以外は `null` |
| `me.name` / `opponent.name` | Web の対戦画面と同じ表示。CPU 戦は「あなた」と「相手プレイヤー」、オンラインは「名前（あなた）」と相手の名前 |
| `hand[].playable` | 自分の手番、保留中の魔法・攻撃がない、コスト（魔法はマナ）が足りる、のすべてを満たす時 `true`（Web でボタンが押せる条件と同じ） |
| `mana` / `max_mana` | 魔法に使うマナ。1 から始まり、自分のターンが来るたび +1、モンスターを倒すたび（攻撃でも魔法でも）倒した側に +1。上限 10 |
| カードの `cost_resource` | `"cost"`（モンスター。召喚にコストを使う）か `"mana"`（魔法。発動にマナを使う）。必要な数は `cost` |
| `hand[].action` | 押した時に呼ぶエンドポイント。モンスターは `play_card`、魔法は `select_spell` |
| `field[].atk` | 今の攻撃力（`base_atk` + 魔法の効果）。`max_hp` はカードの族（tier） |
| `field[].attacked` | このターンもう攻撃したか |
| `pending.spell` | 対象を選ぶ途中の魔法カード（自分の手番の時だけ） |
| `pending.spell_target` | `"opponent"` なら相手の場、`"me"` なら自分の場から対象を選ぶ → `confirm_spell_target` |
| `pending.attacker_index` | 攻撃対象を選ぶ途中の自分のモンスター → `confirm_attack_target` |
| `last_event` | 直前の演出用イベント（下記）。なければ `null` |
| `log` | 見ている人向けのログ（最大 30 行、古い順）。相手がドローしたカード名などは伏せてある |

待機中の部屋では盤面がまだないので、`me` / `opponent` / `last_event` は `null`、`log` は `[]` です。

### `last_event` の使い方（演出）

| `type` | 意味 | `index` | `target` |
|---|---|---|---|
| `summon` | 召喚 | `actor` の場の、出たモンスターの位置 | なし |
| `attack` | モンスターへの攻撃 | `actor` の場の、攻撃したモンスターの位置 | `actor` から見た相手側の場の位置。**破壊された時は `null`** |
| `direct` | プレイヤーへの直接攻撃 | `actor` の場の、攻撃したモンスターの位置 | なし |

- `actor` が `"opponent"` で `type` が `attack` なら、`target` は **自分の場** の位置です。
- 同じ `version` の `last_event` は 1 回だけ再生してください（`poll` で同じ盤面を何度も受け取るため）。

---

## 5. 対戦の流れ

### CPU 戦

1. `POST /api/v1/games`（`deck_id`, `difficulty`）で開始。先攻はランダム。
2. 自分の手番（`is_my_turn: true`）: `play_card` / `select_spell` → `confirm_spell_target`、`select_attacker` → `confirm_attack_target` などを行い、最後に `end_turn`。
3. CPU の手番（`cpu_turn: true`）: **約 1.4 秒ごとに `POST cpu_step`** を呼ぶ（Web の画面と同じ速さ）。1 回の呼び出しで CPU が 1 手だけ進むので、そのたびに `last_event` の演出を再生する。`cpu_turn` が `false` になったら自分の手番。
4. `status` が `finished` になったら `winner` を見て勝敗画面へ。

### オンライン戦

1. ホスト: `POST /api/v1/games/rooms` → `room_code` を表示して待つ（`status: "waiting"`）。
2. ホストは **2 秒ごとに `GET poll`**。相手が参加すると `status` が `in_progress` に変わる。
3. ゲスト: `POST /api/v1/games/rooms/join`（`room_code`, `deck_id`）で参加。
4. 対戦中は両者とも 2 秒ごとに `poll` し、**`version` が前回と違う時だけ** `GET /api/v1/games/:id` で状態を取り直す。
5. 自分の手番の操作は CPU 戦と同じ。相手の手番中は `poll` だけ。
6. 待っている間に部屋をやめる時は `DELETE /api/v1/games/:id`。
7. アプリを閉じても、次に開いた時 `GET /api/v1/games/current` で対戦に戻れる。

### ランダムマッチ（知らない人と対戦）

1. `POST /api/v1/games/rooms/random`（`deck_id`）。
   - **200**: 待っている人が見つかり、そのまま対戦が始まった（`status: "in_progress"`）。対戦画面へ。
   - **201**: 待っている人がいなかったので、自分が待つ部屋を作った（`status: "waiting"`, `matchmaking: true`）。「対戦相手を探しています」の画面へ。
2. 待っている間は **2 秒ごとに `GET poll`**。相手が来ると `status` が `in_progress` に変わる。
   - **poll を止めると、20 秒後から相手とマッチしなくなります**（画面を閉じた人と対戦にならないように）。アプリがバックグラウンドから戻ったら、もう一度 `rooms/random` を呼ぶか、`poll` を再開してください。
3. やめる時は `DELETE /api/v1/games/:id`（部屋を閉じるのと同じ）。
4. すでに自分が待っている時に `rooms/random` を呼ぶと、新しい部屋は作らずに同じ部屋を返します（デッキは今回の `deck_id` に変わります）。
5. 2 人が同時に呼んでも、片方が部屋を作り、もう片方がそこに参加します（両方が待ち続けることはありません）。

---

## 6. 不正防止のために返さない情報

対戦状態の JSON（`GameStateSerializer`）は次のものを **絶対に返しません**。

- **相手の手札の中身**（枚数 `hand_count` だけ）
- **両者の山札の中身・並び順**（枚数 `deck_count` だけ）
- **`state` カラムそのもの**、生のログ。ログは見ている人に合わせて、相手がドローしたカード名を伏せたもの（「相手はカードをドローした」）だけを返します。
- **相手の手番中の `pending`**（相手が選んでいる手札の魔法カードがわかってしまうため）。相手の手番中は `pending` の中身が全部 `null` です。
- **ルームコード**（待機中のホスト本人以外）

参加者以外がゲームを見ようとすると 404 で、存在すること自体も隠します。

---

## 7. curl の例

```bash
BASE=http://localhost:3000/api/v1
```

新規登録してトークンを取り出す:

```bash
TOKEN=$(curl -s -X POST $BASE/auth/sign_up -H 'Content-Type: application/json' -d '{"email":"test@example.com","password":"password","password_confirmation":"password","username":"test","device_name":"curl"}' | ruby -rjson -e 'puts JSON.parse(STDIN.read)["token"]')
```

自分の情報:

```bash
curl -s $BASE/me -H "Authorization: Bearer $TOKEN"
```

モンスターを作る（JSON）:

```bash
curl -s -X POST $BASE/cards -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"card":{"name":"炎の竜","card_type":"monster","tier":200,"attack":120,"defense":80}}'
```

画像付きでカードを作る（multipart）:

```bash
curl -s -X POST $BASE/cards -H "Authorization: Bearer $TOKEN" -F 'card[name]=氷の騎士' -F 'card[card_type]=monster' -F 'card[tier]=150' -F 'card[attack]=90' -F 'card[defense]=60' -F 'card[image]=@knight.png;type=image/png'
```

デッキを作ってカードを入れる:

```bash
curl -s -X POST $BASE/decks -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"deck":{"name":"炎デッキ"}}'
```

```bash
curl -s -X POST $BASE/decks/3/cards/12 -H "Authorization: Bearer $TOKEN"
```

CPU 戦を始めて、カードを出し、ターンを終える:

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

オンラインの部屋に参加する:

```bash
curl -s -X POST $BASE/games/rooms/join -H "Authorization: Bearer $TOKEN" -H 'Content-Type: application/json' -d '{"room_code":"ab3k","deck_id":3}'
```

ログアウト:

```bash
curl -s -X DELETE $BASE/auth/sign_out -H "Authorization: Bearer $TOKEN"
```

---

## 8. サーバー側の設定（運用する人向け）

| 項目 | 内容 |
|---|---|
| マイグレーション | `bundle exec rails db:migrate`（`api_tokens` テーブルを追加） |
| CPU のデッキ | `bundle exec rails db:seed`（ないと CPU 戦が 503） |
| `APP_HOST` | 画像 URL のホスト。例 `arcana.example.jp`（`https` になる）、開発では `http://localhost:3000` のようにスキームも指定できる。未設定ならリクエストのホストを使う |
| `config.assume_ssl` | SSL を終端するリバースプロキシの後ろで動かす時は `production.rb` で有効にする（画像 URL が `http://` になるのを防ぐ）。今回は変更していない |
| 画像の保存先 | 本番は今ローカルディスク。サーバーを作り直すと画像が消えるので、S3 などへの移行を検討 |
| レート制限 | 今は入っていない。公開前に `rack-attack` でログインの総当たり対策を入れることを推奨 |
