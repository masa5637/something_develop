# カード画像の AI 判定

カードを作成・編集して画像をアップロードしたとき、保存する前に Claude（Anthropic の AI）で画像を判定します。
不適切と判定された画像は保存されず、フォーム（API では 422 `validation_failed`）にエラーが出ます。

## 動き

| 状況 | 結果 |
|---|---|
| 問題なしと判定 | 保存する |
| 不適切と判定（性的・過度な暴力・差別・個人情報など） | 保存しない |
| Claude が判定自体を断った | 不適切とみなして保存しない |
| `ANTHROPIC_API_KEY` が設定されていない | 判定しないで保存する |
| API の障害・タイムアウト（30秒、再試行1回） | 判定しないで保存する（ログに `[ImageModerator]` と出る） |
| HEIC など Claude が読めない形式、5MB 超 | 判定しないで保存する |
| 画像を変えない更新、カードのコピー | 判定しない |

- 判定の中身は `app/services/image_moderator.rb`（基準は `SYSTEM_PROMPT`）。
- モデルは `claude-opus-5-6`、`effort: "low"`。画像1枚あたり約1円が目安です。
- 送った画像は Anthropic 側で30日間保存されます（Claude Opus 5.6 の条件）。

## キーの設定

1. https://platform.claude.com で API キーを作る。
2. プロジェクト直下の `.env`（Git には入らない）に書く。

   ```
   ANTHROPIC_API_KEY=sk-ant-...
   ```

3. web コンテナを作り直す。`docker-compose.yml` が `.env` の値を web コンテナに渡します。

   ```
   docker compose up -d --force-recreate web
   ```

   `docker compose restart web` では `.env` を読み直さないので、キーが渡りません。

## 確認のしかた

- 判定の結果は毎回 `log/development.log`（本番は `log/production.log`）に残ります。

  ```
  [ImageModerator] status=rejected category="sexual" reason="..." type=image/jpeg bytes=198359
  ```

  `status` は `ok`（保存）、`rejected`（保存しない）、`skipped`（判定しないで保存）のどれかです。`skipped` のときは `reason` に理由が入ります（`disabled` はキーなし）。
- キーがないままサーバーを起動すると、起動時に「ANTHROPIC_API_KEY が設定されていないため…」という警告がログに出ます。

本番環境では、サーバーの環境変数に `ANTHROPIC_API_KEY` を設定してください。キーをリポジトリのファイルに書かないでください。
