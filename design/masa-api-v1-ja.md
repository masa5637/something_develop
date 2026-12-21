# ARCANA iOS版のための JSON API（/api/v1）導入ガイド

masaさんへ

いつもありがとうございます。Patrick です。
ARCANA の iOS 版を、Web をそのまま表示する方式ではなく、**SwiftUI だけで作るネイティブアプリ**として作り直すことにしました。そのために、Rails 側に iOS アプリ専用の **JSON API** を追加していただきたく、このドキュメントをまとめました。

このファイルの「3. Claude Code に貼り付けるプロンプト」をそのままコピーして、masaさんのマシンの Claude Code に貼り付ければ、作業が進むように書いてあります。

---

## 1. はじめに（なぜ API が必要か）

- 新しい iOS アプリは画面をすべて SwiftUI で描画します。Rails の HTML は使わず、**データのやり取りだけ**をサーバーと行います。
- そのため、ログイン、カード、デッキ、ロビー、対戦の操作を JSON で受け渡しできる API が必要です。
- **Web サイトは何も変わりません。** API はすべて `/api/v1/` の下に「追加」する形で作り、既存のルート、画面、動作には手を入れません。
- 対戦ルール（コスト、攻撃、魔法、CPU の行動、オンライン部屋）は今の `Game` モデルにすべて入っているので、API からも同じメソッドを呼びます。ルールを二重に書くことはしません。Web と iOS で同じルールが動くので、バランス調整も今まで通り `game.rb` と `card.rb` を直すだけで済みます。

### `app-ios` ブランチについて

以前お送りした `app-ios` ブランチ（Hotwire Native 版）の変更は、**API には一切必要ありません。** API 作業は `main` から新しいブランチを切って進めてください。

| `app-ios` の変更 | 用途 | API に必要か |
|---|---|---|
| `ApplicationController#after_sign_in_path_for` / `after_sign_out_path_for` の上書き | Hotwire Native のログイン画面（モーダル）を閉じるため | 不要 |
| `config/initializers/devise.rb` の `config.sign_out_via = [:get, :delete]` | Hotwire Native からフォームでログアウトするため | 不要（API のログアウトは自前のトークン削除で行います） |
| 各ビューの `content_for :title`、`layouts/application.html.erb` の `hotwire-native` クラス、`turbo-visit-control` の条件分岐 | ネイティブのナビゲーションバーにタイトルを出すため | 不要 |
| `application.css` の `.hotwire-native` 用スタイル | アプリ内で Web のヘッダーを隠すため | 不要 |
| `games/_poll.html.erb` のタイマー停止処理 | 画面遷移後にポーリングを止めるため | 不要 |
| ログイン・新規登録フォームの `data-turbo` 切り替え、ホームのログアウトリンク | Hotwire Native 用 | 不要 |

`app-ios` ブランチは `main` にマージしなくて大丈夫です（Hotwire 版を今後使うかどうかは別途相談させてください）。API のプロンプトでは `ApplicationController` と `devise.rb` に触らないよう指示しているので、将来どちらをマージしても衝突はほぼ起きない想定です。

---

## 2. チェックリスト（masaさんに決めていただくこと、やっていただくこと）

作業前に目を通していただき、決めた内容を Patrick に教えてください。迷うものは「おすすめ」のままで大丈夫です。

- [ ] **マージ方針**
  - おすすめ: `main` から `feature/api-v1` ブランチを作成し、PR を出してレビュー後に masaさんがマージ。Claude Code にはマージさせません。
  - `app-ios` ブランチはマージ不要です（上の表を参照）。

- [ ] **トークン認証の方式**
  - おすすめ: 追加の gem を使わず、`api_tokens` テーブルに**トークンのハッシュ（SHA-256）だけ**を保存し、`Authorization: Bearer <token>` ヘッダーで認証する方式。
  - 理由: Devise はそのまま使え（パスワード確認は Devise の `valid_password?`）、gem が増えず、ログアウトや退会でトークンを即座に無効にできます。生のトークンは DB に残らないので、DB が漏れてもそのままでは使えません。
  - JWT（`devise-jwt`）は無効化のために結局テーブルが必要になり、サーバー1台の構成ではメリットが小さいので見送りを提案します。
  - 有効期限: おすすめは **90日**（定数で変更可能にします）。期限切れや無効なトークンは 401 を返し、アプリ側でログイン画面に戻します。

- [ ] **CORS**
  - **不要です。** CORS はブラウザだけのルールで、ネイティブアプリの通信には関係ありません。`rack-cors` の追加も不要です。

- [ ] **本番の HTTPS の URL**
  - iOS は原則 HTTPS 必須（App Transport Security）です。本番のベース URL（例: `https://xxxx/`）を教えてください。
  - `config.force_ssl = true` は設定済みです。SSL を終端するリバースプロキシ（nginx やロードバランサー）の後ろで動かしている場合は、`config.assume_ssl = true` も有効にしてください。これがないと画像 URL が `http://` で生成されることがあります。

- [ ] **Active Storage の画像 URL のホスト**
  - API はカード画像を**絶対 URL**（`https://.../rails/active_storage/blobs/...`）で返します。URL はリクエストのホストから作りますが、念のため本番の `APP_HOST` 環境変数（例: `arcana.example.jp`）を設定していただけると確実です。
  - 本番の保存先は今 `:local`（サーバーのディスク）です。サーバーを作り直すと画像が消えるので、将来 S3 などに移すかどうかもご検討ください（今回の API 作業には必須ではありません）。
  - アップロード制限: おすすめは API 側で **JPEG / PNG / HEIC / WebP、5MB まで**。モデルのバリデーションは変えないので Web には影響しません。

- [ ] **アプリ内での退会（アカウント削除）**
  - App Store の審査ガイドライン **5.1.1(v)** により、アプリ内でアカウントを作れる場合は、**アプリ内からアカウントを削除できること**が必須です。そのため `DELETE /api/v1/me` を追加します（誤操作防止のためパスワードの再入力を必須にします）。
  - 退会時の対戦データの扱いを決めていただく必要があります（下の「決めていただきたいこと」を参照）。
  - ログイン方法はメールとパスワードだけなので、「Sign in with Apple」の追加は必須ではありません。

- [ ] **レート制限（任意）**
  - Rails 7.1 には標準のレート制限がありません（7.2 から）。ログインの総当たり対策として `rack-attack` gem を入れるかどうかご判断ください。おすすめは「今回は入れず、公開前に追加」です。

- [ ] **秘密情報（credentials）**
  - 今回の方式では新しい秘密鍵は不要です（トークンはランダム生成、DB にはハッシュのみ）。
  - `APP_HOST` などは環境変数で設定し、リポジトリにトークンやパスワードを書かないでください。
  - `config/initializers/devise.rb` の `mailer_sender` は初期値のままですが、今回は変更不要です。

- [ ] **テストの現状確認**
  - 現在の `test/fixtures/users.yml` は2人とも email が空なので、ユニーク制約でテスト全体がエラーになる可能性が高いです。また `test/controllers/` には scaffold で自動生成されたテスト（存在しないルート `sessions_new_url` など）が残っています。
  - プロンプトでは「まず現状のテスト結果を記録し、API とは別のコミットで最小限だけ直す。テストを削除する場合は masaさんに確認する」と指示しています。

---

## 3. Claude Code に貼り付けるプロンプト

下のブロックを**丸ごと**コピーして、ARCANA リポジトリのフォルダで起動した Claude Code に貼り付けてください。

````text
あなたはこの Rails アプリ（ARCANA: カードバトルゲーム）に、iOS ネイティブアプリ（SwiftUI）用の JSON API を追加します。
以下の指示に従って作業してください。分からない点や、指示どおりにすると既存の動作が変わってしまう点があれば、作業を止めて私（masa）に質問してください。

# 0. 前提と絶対に守ること

- 環境: Rails 7.1.6 / Ruby 3.3.6 / PostgreSQL 15 / Docker Compose / Devise / turbo-rails / importmap / Active Storage（Card has_one_attached :image）。
- API はすべて `/api/v1/` の下に「追加」する。既存の Web のルート、コントローラーの動作、画面、メッセージは変えない。
- `ApplicationController` と `config/initializers/devise.rb` は変更しない。
- 対戦ルールを API 側に書き直さない。必ず `Game` モデルの既存メソッドを呼ぶ。
- 今のロジックがコントローラーにあるもの（デッキへのカード追加ルール、ルーム参加、カード複製）は、モデルかサービスオブジェクトに移し、Web と API の両方から同じ処理を呼ぶ。Web の表示メッセージ（日本語の alert / notice）とリダイレクト先は一字一句変えない。
- 重い gem は追加しない（JWT、ActiveModelSerializers、rack-cors などは不要）。jbuilder は Gemfile にあるが、今回はシリアライザを素の Ruby クラス（PORO）で書く。
- Web の画面がこれまで通り動き、既存テストが（下の手順で修正したうえで）すべて通ること。
- コミットはこまめに分けてよいが、`main` へのマージは絶対にしない。PR を作るところまで。
- トークン、パスワード、秘密情報をリポジトリのファイルに書かない。

# 1. ブランチと現状確認

1. `git checkout main && git pull` のあと `git checkout -b feature/api-v1`。
2. 現状を把握するため、次を読む: `db/schema.rb`、`config/routes.rb`、`app/models/*.rb`（特に `game.rb`）、`app/controllers/*.rb`、`app/views/games/show.html.erb` と部分テンプレート、`app/views/lobby/index.html.erb`、`test/` 以下。
3. テストの現状を記録する:
   - `docker compose up -d`
   - `docker compose exec -e RAILS_ENV=test web bundle exec rails db:prepare`
   - `docker compose exec web bundle exec rails test`
   - 注意: `bin/rails` に実行権限がない場合があるので、必ず `bundle exec rails` を使う。
4. 現状のテストが失敗・エラーになる場合（例: `test/fixtures/users.yml` の2ユーザーの email が両方空でユニーク制約違反、scaffold が生成した `test/controllers/*_test.rb` が存在しないルートを使っている、など）は、結果を私に報告したうえで、API とは別のコミット「テスト基盤の修正」で最小限だけ直す。
   - fixture には一意の email と `encrypted_password: <%= Devise::Encryptor.digest(User, "password") %>` を入れる。cards の fixture は `card_type: monster`、`tier: 100`、`attack: 50`、`defense: 50` など、モデルのルールに合う値にする。games の fixture は `mode: cpu`、`status: finished`、`state: {}` など有効な値にする。
   - scaffold の自動生成テストを削除する必要がある場合は、削除前に私に確認する。ログイン状態にする（`Devise::Test::IntegrationHelpers` の `sign_in`）などの修正で通せるならそちらを優先する。

# 2. トークン認証

方式: `api_tokens` テーブルに SHA-256 ハッシュだけを保存し、`Authorization: Bearer <token>` で認証する。Devise はパスワード確認（`valid_password?`）とユーザー登録のバリデーションにだけ使い、API ではセッションや Cookie を使わない。

1. マイグレーション `create_api_tokens`:
   - `user_id`（references, null: false, foreign_key: true）
   - `token_digest`（string, null: false, unique index）
   - `name`（string, 端末名。例 "iPhone"）
   - `last_used_at`（datetime）
   - `expires_at`（datetime, null: false）
   - timestamps
2. `app/models/api_token.rb`:
   - `TTL = 90.days`
   - `self.issue!(user:, name: nil)` → `SecureRandom.base58(32)` で生トークンを作り、`Digest::SHA256.hexdigest` を保存。戻り値は `[record, raw_token]`。生トークンは DB に保存しない。
   - `self.authenticate(raw_token)` → digest で検索し、`expires_at > Time.current` のものだけ返す。
   - `touch_last_used!` → 前回から1分以上経っている時だけ `last_used_at` を更新する（毎リクエストの書き込みを避ける）。
   - `scope :active`。
3. `User` に `has_many :api_tokens, dependent: :delete_all` を追加（既存の関連とバリデーションは変えない）。
4. ログアウトはそのトークンの行を削除。退会時はすべて削除。

# 3. ベースコントローラー

`app/controllers/api/v1/base_controller.rb`:

- `class Api::V1::BaseController < ActionController::API`
- `include ActionController::HttpAuthentication::Token::ControllerMethods`
- `before_action :authenticate!`（認証不要のアクションは各コントローラーで `skip_before_action`）
- `current_user` は API 用に自前で定義（Devise のヘルパーとは混ぜない）。
- エラーは必ず次の形式で返す:
  ```json
  { "error": { "code": "not_found", "message": "見つかりません", "details": {} } }
  ```
- `rescue_from`:
  - `ActiveRecord::RecordNotFound` → 404 `not_found`
  - `ActionController::ParameterMissing` → 422 `parameter_missing`
  - `ActiveRecord::RecordInvalid` → 422 `validation_failed`（`details.messages` に `full_messages`）
  - 認証失敗 → 401 `unauthorized`（ヘッダー `WWW-Authenticate: Bearer`）
  - 権限なし → 403 `forbidden`
- バリデーションエラーは `render_validation_errors(record)` ヘルパーで 422 を返す（`details.messages` に日本語の `full_messages`、`details.fields` に `errors.to_hash`）。
- 画像 URL: シリアライザに URL 生成用のヘルパー（例: `->(attachment) { rails_blob_url(attachment) }`）を渡す。ホストはリクエストから取り、`ENV["APP_HOST"]` があればそれを優先する。本番で `http://` にならないよう注意する（必要なら `production.rb` の `config.assume_ssl` を有効にする案を PR 説明に書く。勝手に本番設定を変えない）。
- JSON のキーは snake_case、日時は ISO8601。

# 4. エンドポイント

ルーティングは `config/routes.rb` の最後に `namespace :api do namespace :v1 do ... end end` を追加し、既存のルートは一切変えない。すべて `defaults: { format: :json }`。
認証が必要なものは `Authorization: Bearer <token>` 必須。

## 4-1. 認証・アカウント（Api::V1::AuthController / Api::V1::MeController）

1. `POST /api/v1/auth/sign_up`（認証不要）
   - body: `{ "email": "", "password": "", "password_confirmation": "", "username": "", "device_name": "iPhone" }`
   - Devise の User バリデーション（email 形式、パスワード 6〜128 文字）をそのまま使う。
   - 201: `{ "token": "...", "token_type": "Bearer", "expires_at": "...", "user": { "id": 1, "email": "...", "username": "..." } }`
   - 422: `validation_failed`
2. `POST /api/v1/auth/sign_in`（認証不要）
   - body: `{ "email": "", "password": "", "device_name": "iPhone" }`
   - `User.find_for_authentication(email:)` と `valid_password?` で確認。
   - 200: sign_up と同じ形式。
   - 401: `invalid_credentials`（メールが存在するかどうかを区別しないメッセージ「メールアドレスまたはパスワードが正しくありません」）
   - CPU 用ユーザー（`cpu_bot@arcana.local`）ではログインできないようにする（401）。
3. `DELETE /api/v1/auth/sign_out` → 使っているトークンだけ削除。204。
4. `GET /api/v1/me` → 200 `{ "user": { "id", "email", "username", "created_at" } }`
5. `DELETE /api/v1/me`（App Store ガイドライン 5.1.1(v) のアプリ内退会）
   - body: `{ "password": "..." }`。パスワードが違えば 401 `invalid_credentials`。
   - トランザクション内で:
     a. この人がホストまたはゲストのゲームをすべて削除する（`Game.where(user_id: id).or(Game.where(guest_id: id))`）。理由: `games.guest_id` に外部キーがあり、`User has_many :games, dependent: :destroy` だけではゲスト側の行が残って削除に失敗するため。また相手の対戦の state が削除されたカード ID を参照して `Card.find` が失敗するのを防ぐため。
     b. `api_tokens` を削除。
     c. `user.destroy!`（cards、decks、deck_cards は既存の dependent で消える）。
   - 204。
   - この処理はモデル（例: `User#destroy_account!`）かサービス（`Accounts::Destroy`）に置く。

## 4-2. ルール（Api::V1::RulesController）

`GET /api/v1/rules`（認証不要）: iOS 側に数値を直書きしないため、モデルの定数をそのまま返す。新しいルールは作らない。
```json
{
  "card": {
    "tiers": [300, 200, 150, 100],
    "max_cost": 10,
    "max_effect_value": 300,
    "monster_costs": { "100": 1, "150": 2, "200": 3, "300": 5 },
    "effect_targets": { "enemy_monster": "相手モンスター1体", "...": "..." },
    "target_costs": { "enemy_monster": 1, "...": 0 },
    "effect_actions": { "destroy": "破壊（即死）させる", "...": "..." },
    "action_costs": { "destroy": 3, "...": 1 },
    "actions_require_value": ["damage", "heal", "atk_up", "atk_down"],
    "single_target_effects": ["enemy_monster", "self_monster"]
  },
  "deck": { "max_cards": 25, "min_monster": 5, "min_spell": 5, "max_tier_300": 2 },
  "game": { "player_start_hp": 2000, "cpu_start_hp": 2000, "hand_size": 5, "field_limit": 5, "start_cost": 3, "cost_refund_rate": 0.5 },
  "difficulties": [ { "key": "easy", "label": "弱" }, { "key": "mid", "label": "中" }, { "key": "hard", "label": "強" } ]
}
```
- 難易度は今ロビーのビューにしかないので、`Game::DIFFICULTIES = { "easy" => "弱", "mid" => "中", "hard" => "強" }.freeze` をモデルに追加し、API はそれを使う（Web のビューは変えなくてよい）。

## 4-3. カード（Api::V1::CardsController）

すべて `current_user.cards` の範囲だけ。他人のカードは 404。

カードの JSON（`CardSerializer`）:
```json
{
  "id": 12, "name": "炎の竜", "card_type": "monster",
  "tier": 200, "attack": 120, "defense": 80,
  "effect_target": null, "effect_action": null, "effect_value": null,
  "effect_description": null,
  "cost": 3,
  "image_url": "https://.../rails/active_storage/blobs/redirect/...",
  "created_at": "...", "updated_at": "..."
}
```
（魔法カードは `tier/attack/defense` が null、`effect_*` と `effect_description`（`Card#effect_description`）が入る。画像がなければ `image_url: null`。）

1. `GET /api/v1/cards` → 200 `{ "cards": [...] }`
2. `GET /api/v1/cards/:id` → 200 `{ "card": {...} }`
3. `POST /api/v1/cards`
   - JSON: `{ "card": { "name", "card_type", "tier", "attack", "defense", "effect_target", "effect_action", "effect_value" } }`
   - 画像付きは `multipart/form-data` で `card[name]`、`card[image]` など（Web と同じパラメータ名）。
   - 許可パラメータは Web の `card_params` と同じ。
   - 画像は API 側だけで content_type（image/jpeg, image/png, image/heic, image/webp）と 5MB 以下をチェックし、違反は 422 `invalid_image`。モデルのバリデーションは変えない。
   - 201 / 422 `validation_failed`（「攻撃力と防御力の合計は200族と一致させてください」などモデルのメッセージがそのまま出る）
4. `PATCH /api/v1/cards/:id` → 200 / 422（JSON でも multipart でも可）
5. `DELETE /api/v1/cards/:id` → 204（Web と同じく `deck_cards` も消える）
6. `POST /api/v1/cards/:id/duplicate` → 201 `{ "card": {...} }`
   - 今 `CardsController#duplicate` にある処理（`dup` して画像の blob を付け直す）を `Card#duplicate!`（または同等のモデルメソッド）に移し、Web と API で共用する。Web の notice / alert は変えない。

## 4-4. デッキ（Api::V1::DecksController）

すべて `current_user.decks` の範囲だけ。

デッキの JSON（`DeckSerializer`）:
```json
{
  "id": 3, "name": "炎デッキ",
  "total_count": 12, "monster_count": 7, "spell_count": 5, "tier_300_count": 1,
  "valid_for_battle": true,
  "rule_violations": [],
  "card_ids": [12, 15, 18]
}
```
- `rule_violations` は `Deck` に追加する読み取り専用メソッドで、既存の定数（MAX_CARDS, MIN_MONSTER, MIN_SPELL, MAX_TIER_300）から日本語メッセージの配列を作る（例: 「モンスターが5枚未満です」）。`valid_for_battle?` の判定ロジックは変えない。
- `GET /api/v1/decks/:id` では `cards`（CardSerializer の配列）も返す。

1. `GET /api/v1/decks` → 200 `{ "decks": [...] }`（一覧では `cards` は省略可）
2. `GET /api/v1/decks/:id` → 200 `{ "deck": {..., "cards": [...] } }`
3. `POST /api/v1/decks` body `{ "deck": { "name": "..." } }` → 201
4. `PATCH /api/v1/decks/:id` body `{ "deck": { "name": "..." } }` → 200
5. `DELETE /api/v1/decks/:id` → 204
6. `POST /api/v1/decks/:id/cards/:card_id` → 200 `{ "deck": {...} }`
   - 今 `DecksController#add_card` にある3つのルール（同じカードは1枚まで、`Deck::MAX_CARDS` 枚まで、300族は2枚まで）を `Deck#add_card(card)`（エラー時は理由のシンボルを返す、など）に移し、Web と API で共用する。Web の alert 文言とリダイレクトは変えない。
   - エラー: 422 `already_in_deck` / `deck_full` / `tier_300_limit`（message は Web と同じ日本語）。カードが自分のものでなければ 404。
7. `DELETE /api/v1/decks/:id/cards/:card_id` → 200 `{ "deck": {...} }`

## 4-5. ロビーと対戦開始（Api::V1::GamesController）

1. `POST /api/v1/games`（CPU 戦）
   - body: `{ "deck_id": 3, "difficulty": "easy" }`
   - `difficulty` が `Game::DIFFICULTIES` にない場合は 422 `invalid_difficulty`。
   - デッキは `current_user.decks.find`（なければ 404）。
   - `Game.start_for(user:, deck:, difficulty:)` をそのまま呼ぶ。CPU デッキがない時の `ActiveRecord::RecordNotFound` は 503 `cpu_deck_missing`（「rails db:seed を実行してください」）にする。
   - 現在の Web の CPU 戦はデッキのルール（valid_for_battle?）をチェックしていない。API も同じ動作にする（チェックを足すかどうかは私が後で決める。PR 説明に書いておくこと）。
   - 201 `{ "game": <GameStateSerializer の結果> }`
2. `POST /api/v1/games/rooms`（オンライン部屋を作る）
   - body: `{ "deck_id": 3 }`
   - Web の `create_room` と同じチェック（デッキなし → 422 `deck_required`「デッキを選んでください」、ルール未達 → 422 `deck_invalid`、message は `GamesController::DECK_RULE_MESSAGE`）。
   - `Game.create_room!` を呼ぶ。201 `{ "game": { "id": 10, "mode": "online", "status": "waiting", "room_code": "AB3K", "version": "..." } }`
3. `POST /api/v1/games/rooms/join`
   - body: `{ "room_code": "ab3k", "deck_id": 3 }`（前後の空白を除いて大文字にする。Web と同じ）
   - 今 `GamesController#join_room` にあるトランザクションと行ロック（`Game.lock.find_by(room_code:, status: "waiting")`）の処理を、`Game.join_by_code!(code:, guest:, deck:)` などモデルかサービス（例: `Games::JoinRoom`）に移し、Web と API で共用する。Web の alert 文言とリダイレクトは変えない。
   - エラー: 404 `room_not_found`「ルームが見つかりません。コードを確認してください」/ 422 `own_room`「自分で作った部屋には参加できません」/ 422 `deck_required` / 422 `deck_invalid`
   - 200 `{ "game": <GameStateSerializer> }`
4. `DELETE /api/v1/games/:id`（待機中の部屋を閉じる）
   - ホスト本人かつ `waiting?` の時だけ削除して 204。それ以外は 409 `cannot_close`。
5. `GET /api/v1/games/current`（続きから再開する）
   - iOS のホーム画面に「対戦中のゲームがあります・再開する」を出すために使う。アプリを閉じても対戦に戻れるようにする。
   - ログイン中のユーザーがホストまたはゲストで、`status` が `in_progress` か `waiting` の最新のゲームを1件返す。
   - 200 `{ "game": <GameStateSerializer の結果> }`。なければ 200 `{ "game": null }`。
   - ルーティングでは `/games/:id` より前に定義すること（`current` が id として扱われないように）。
6. `GET /api/v1/games`（最近の対戦）
   - iOS のホーム画面の「最近の対戦」に使う。ホストまたはゲストとして参加した `finished` のゲームを新しい順に最大20件返す。
   - 各要素: `{ "id": 10, "mode": "cpu", "difficulty": "hard", "opponent_name": "CPU", "result": "win" | "lose", "finished_at": "2026-12-20T09:00:00Z" }`
   - `result` は `winner` と自分の側（`side_for(current_user)`）から計算する。相手の手札やデッキの中身は返さない。

## 4-6. 対戦（Api::V1::GamesController）

共通:
- `set_game`: `Game.find(params[:id])` と `side_for(current_user)`。参加者でなければ 404（Web と同じく存在を隠す）。
- すべての操作は Web の `act` と同じく `@game.with_lock { ... }` の中で実行する。
- 実行前のチェック（ルールの判定はモデルに任せ、API はここだけ確認する）:
  - `in_progress?` でなければ 409 `game_not_in_progress`
  - 自分の手番でなければ 409 `not_your_turn`（`cpu_step` と `surrender` を除く）
  - 必須の整数パラメータがなければ 422 `parameter_missing`
- 成功時は常に 200 `{ "game": <GameStateSerializer> }` を返す。モデルのメソッドは条件を満たさない時に何もせず戻ったり、本人にだけ見えるログ（「コストが足りません」など）を残したりするので、iOS 側は返ってきた `log` を見て表示する。

エンドポイント（Web の `games` の member ルートと1対1に対応）:

| メソッド | パス | パラメータ | 呼ぶメソッド |
|---|---|---|---|
| GET | `/api/v1/games/:id` | なし | 状態の取得のみ |
| GET | `/api/v1/games/:id/poll` | なし | 下記参照 |
| POST | `/api/v1/games/:id/play_card` | `card_id` | `play_card(side, card_id)`（魔法なら内部で select_spell になる） |
| POST | `/api/v1/games/:id/select_spell` | `card_id` | `select_spell(side, card_id)` |
| POST | `/api/v1/games/:id/confirm_spell_target` | `target_index` | `confirm_spell_target(side, target_index)` |
| POST | `/api/v1/games/:id/cancel_spell` | なし | `cancel_spell(side)` |
| POST | `/api/v1/games/:id/select_attacker` | `attacker_index` | `select_attacker(side, attacker_index)`（相手の場が空なら直接攻撃まで進む） |
| POST | `/api/v1/games/:id/confirm_attack_target` | `target_index` | `confirm_attack_target(side, target_index)` |
| POST | `/api/v1/games/:id/cancel_attack` | なし | `cancel_attack(side)` |
| POST | `/api/v1/games/:id/attack` | `attacker_index`, `target_index`（任意） | `attack(side, attacker_index, target_index)` |
| POST | `/api/v1/games/:id/end_turn` | なし | `end_turn(side)` |
| POST | `/api/v1/games/:id/cpu_step` | なし | `cpu_step`（CPU 戦のみ。オンラインなら 422 `not_cpu_game`） |
| POST | `/api/v1/games/:id/surrender` | なし | `surrender(side)` |

`poll` の応答（軽量。2秒ごとに呼ばれる想定）:
```json
{ "version": "2026-12-21T10:00:00.123456Z", "status": "in_progress", "is_my_turn": true, "cpu_turn": false }
```
- `version` は Web の poll と同じ `updated_at.utc.iso8601(6)`。iOS は version が変わった時だけ `GET /api/v1/games/:id` を呼ぶ。
- `cpu_turn` は「CPU 戦で CPU の手番」の時 true。iOS は約1.4秒ごとに `cpu_step` を呼ぶ（Web の画面と同じ動き）。
- 待機中の部屋では `status: "waiting"` を返し、相手が参加すると `in_progress` に変わる。
- 既存の Web の `poll` アクションは変更しない。

## 4-7. 対戦状態のシリアライザ（不正防止のため最重要）

`app/serializers/game_state_serializer.rb`（PORO）を作る。引数は `game`、`viewer_side`（`side_for(current_user)` の結果）、画像 URL ヘルパー。
内部の "player" / "cpu" という名前（オンライン戦ではゲストが "cpu" 側）は外に出さず、必ず見ている人から見た `me` / `opponent` に変換する。

必ず守ること:
- 相手の手札の中身、相手と自分の山札の中身（カード ID の並び）は絶対に返さない。枚数だけ返す。
- ログは `state["log"]` を直接返さない（相手がドローしたカード名が入っているため）。必ず `game.log_lines(viewer_side)` を使う（相手には伏せた文章、本人だけのメッセージの出し分けが既に実装されている）。
- `pending_spell_id` と `pending_attacker_index` は自分の手番の時だけ返す（相手の手番中に返すと、相手が選んだ手札の魔法カードがばれる）。Web の `show.html.erb` も `my_turn` の時だけ表示している。
- `state` カラムをそのまま返すことは禁止。
- `room_code` は待機中かつホスト本人の時だけ返す。

形式の例:
```json
{
  "id": 10,
  "mode": "cpu",
  "difficulty": "easy",
  "status": "in_progress",
  "version": "2026-12-21T10:00:00.123456Z",
  "turn_count": 4,
  "is_my_turn": true,
  "can_attack_this_turn": true,
  "cpu_turn": false,
  "winner": null,
  "me": {
    "name": "あなた",
    "avatar_label": "ma",
    "hp": 1650, "max_hp": 2000,
    "cost": 5, "max_cost": 10,
    "deck_count": 14, "hand_count": 5,
    "hand": [
      { "card": { "...CardSerializer..." }, "playable": true, "action": "play_card" }
    ],
    "field": [
      { "index": 0, "card": { "...CardSerializer..." }, "current_hp": 150, "max_hp": 200,
        "atk": 140, "base_atk": 120, "def": 80, "attacked": false }
    ]
  },
  "opponent": {
    "name": "CPU",
    "avatar_label": "CPU",
    "hp": 1200, "max_hp": 2000,
    "cost": 4, "max_cost": 10,
    "deck_count": 13, "hand_count": 4,
    "field": [ { "index": 0, "...": "同じ形式" } ]
  },
  "pending": {
    "spell": null,
    "spell_target": null,
    "attacker_index": null
  },
  "last_event": { "type": "attack", "actor": "opponent", "index": 0, "target": 1 },
  "log": ["あなたのターンです", "相手の炎の竜があなたのスライムを攻撃！ 40ダメージ！"]
}
```
補足:
- `name` / `avatar_label` は `display_name` / `avatar_label` を使う。CPU 戦の表示名は Web と同じ扱い（CPU 戦の相手は「相手プレイヤー」、自分は「あなた」など）でよい。
- `hand[].playable` は Web の `disabled` 条件の逆（自分の手番、保留中の魔法・攻撃がない、`can_afford?`）。`action` はモンスターなら `play_card`、魔法なら `select_spell`。
- `field` は `game.field_monsters(side)` を使う。`max_hp` はカードの `tier`、`base_atk` は `card.attack`。
- `pending.spell` は CardSerializer、`pending.spell_target` は `effect_target` が `enemy_monster` なら `"opponent"`、`self_monster` なら `"me"`。
- `last_event` の `side` は `actor: "me" | "opponent"` に変換する。`type` は `summon` / `attack` / `direct`。`target` は相手側フィールドの index（破壊された時は null）。iOS はこれを使って攻撃・召喚のエフェクトを再生する。
- `winner` は `finished?` の時だけ `"me"` か `"opponent"`、それ以外は null（`Game#winner` は終了前でも値を返すため）。
- `can_attack_this_turn` は `turn_count != 1`（先攻1ターン目は攻撃不可のルール）。
- `cpu_turn` は `cpu_mode? && in_progress? && turn == "cpu"`。
- N+1 を避けるため、カードはまとめて `Card.with_attached_image.where(id: ...)` で読み込んでから組み立てる（`field_monsters` を使う場合も、結果のカードに画像を preload できるよう工夫する。難しければ現状維持でよい）。

# 5. テスト（minitest）

- `test/integration/api/v1/` に、エンドポイントごとのリクエストテスト（`ActionDispatch::IntegrationTest`）を作る。
- 共通ヘルパー（例: `test/support/api_helper.rb` を `test_helper.rb` から読み込む）に `auth_headers(user)`（`ApiToken.issue!` を使う）と `json` を用意。
- CPU 戦のテストでは、`cpu_bot@arcana.local` ユーザーと `CPU_EASY_` で始まる名前の CPU デッキをテスト内で作る（seeds に依存しない）。
- 最低限確認すること:
  - 認証: sign_up / sign_in 成功、パスワード違い 401、トークンなし 401、期限切れ 401、sign_out 後のトークンは 401、退会でユーザー・カード・デッキ・関係するゲーム・トークンが消える、パスワード違いの退会は 401。
  - カード: CRUD、他人のカードは 404、ルール違反は 422、multipart の画像アップロードで `image_url` が返る、duplicate。
  - デッキ: CRUD、カードの追加・削除、3つのルール違反がそれぞれ 422、`rule_violations` の内容。
  - ゲーム: CPU 戦の開始、難易度不正 422、部屋作成、コードで参加（小文字でも可）、自分の部屋に参加 422、存在しないコード 404、待機中の部屋を閉じる。
  - 対戦: 手番でない操作は 409、`play_card` でコストが減り場に出る、`end_turn`、`cpu_step` で CPU が進む、`surrender` で `status: finished` と `winner`。
  - 不正防止: レスポンスに相手の手札のカード ID、山札の ID 配列、`state` キーが含まれないこと。相手のドローのカード名がログに出ないこと。相手の手番中に `pending` が null であること。
  - 参加者以外がゲームを見ると 404。
- 既存の Web 側のテストも全部通ること。共用化のためにモデルへ移したメソッド（`Deck#add_card`、ルーム参加、`Card#duplicate!`）にはモデルテストも追加する。

# 6. ドキュメント

`docs/api.md` を日本語で作る:
- 認証の流れ（sign_up / sign_in でトークン取得、`Authorization: Bearer`、401 で再ログイン、有効期限）
- エラー形式と code の一覧
- 全エンドポイントの表（メソッド、パス、パラメータ、レスポンス例、エラー）
- 対戦の流れ（poll で version を見る、CPU 戦の cpu_step を約1.4秒ごと、オンラインの待機から開始まで、last_event の使い方）
- 不正防止のために返さない情報の説明
- curl の例をいくつか

# 7. 最後に

1. `docker compose exec web bundle exec rails test` を実行し、すべて通ることを確認する（`bin/rails` ではなく `bundle exec rails` を使う）。
2. ブラウザで Web 版を軽く確認する: ログイン、カード作成、デッキへのカード追加（ルール違反の alert を含む）、CPU 戦の開始と数ターン、部屋の作成と参加。表示とメッセージが変わっていないこと。
3. `feature/api-v1` を push し、`main` 向けの PR を作成する。マージはしない。
4. PR の説明に書くこと:
   - 追加したエンドポイントの一覧
   - コントローラーからモデル・サービスに移した処理と、Web の動作が変わらない理由
   - テスト基盤の修正内容（あれば）
   - 私が決める必要がある点: CPU 戦でデッキのルールをチェックするか、トークンの有効期限、`config.assume_ssl`、`APP_HOST`、画像の保存先、`rack-attack` の導入
5. 作業の最後に、変更したファイルの一覧とテスト結果を私に報告する。
````

---

## 4. Patrick（iOS 側）に教えていただきたいこと

API の PR ができたら、次の内容を Patrick に共有していただけると助かります。

1. **本番のベース URL**（`https://...`）。開発中に使える検証用の URL があればそれも。
2. **テスト用アカウントの方針**
   - iOS の開発と App Store 審査用に、本番か検証環境にテスト用アカウントを1つ作ってよいか。
   - App Store の審査ではレビュアー用のログイン情報を提出する必要があります。審査用アカウントは masaさんが作るか、Patrick が API から作るか、どちらがよいか。
   - パスワードはチャットに書かず、別の安全な方法で受け渡しましょう。
3. **マージと本番反映の時期**（だいたいの予定で大丈夫です）。
4. **PR の URL**（iOS 側で `docs/api.md` を見ながら実装します）。
5. 上の「決めていただくこと」の結果（特に退会時のデータの扱い、トークンの有効期限、CPU 戦のデッキルール）。

---

## 5. 将来の改善（任意）: ActionCable でリアルタイム対戦

今はオンライン対戦を2秒ごとの `poll` で更新しています。iOS 版の最初のリリースはこのままで十分ですが、将来もっと速く反応させたい場合は ActionCable（WebSocket）が使えます。

- `GameChannel` を作り、トークンで認証して、参加者だけが `game_<id>` を購読できるようにする。
- 各操作の後に「version が変わった」という通知だけを配信し、iOS はそれを受けて `GET /api/v1/games/:id` で状態を取り直す（状態そのものは配信しないので、不正防止のルールはシリアライザ1か所で守れます）。
- 本番では Redis などのアダプタと、リバースプロキシの WebSocket 設定が必要です。
- `poll` はそのまま残し、WebSocket が切れた時の予備にします。

---

## 補足: コードを読んで気づいた点（ご参考）

API 作業とは直接関係ありませんが、気づいた点を共有します。対応するかどうかは masaさんのご判断でお願いします。

- `GamesController::DECK_RULE_MESSAGE` には「20枚以内」と書かれていますが、`Deck::MAX_CARDS` は 25 です。どちらが正しいか確認をお願いします。
- CPU 戦の開始（`GamesController#create`）はデッキのルールも難易度の値もチェックしていません。またロビーの CPU 戦フォームは `deck_id` に常に「最初のデッキ」を送っています。
- 対戦中に自分のカードを削除・編集すると、対戦の state が参照しているカードが消えたり変わったりして、`Card.find` でエラーになる可能性があります（Web でも同じです）。
- `config/routes.rb` の `resources :battle, only: [:show]` に対応するコントローラーがありません。また `get 'cards/index'` などの scaffold の名残りがあります（今回は触りません）。
- 本番の Active Storage がローカルディスクなので、サーバーを作り直すとカード画像が消えます。

よろしくお願いします。
