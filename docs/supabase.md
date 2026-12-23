# Supabase を使う（本番: Render）

本番のデータベースとカード画像の保存先を Supabase にする手順です。
Render の無料プランは、データベースが一定期間で消え、サーバーのディスクに置いた画像もデプロイのたびに消えるためです。

キーやパスワードは、すべて Render の Environment に入れます。リポジトリのファイルには書きません。

## 1. Supabase のプロジェクトを作る

1. https://supabase.com でプロジェクトを作る。Region は Tokyo（Northeast Asia）がおすすめ。
2. データベースのパスワードを決める（あとで使うので控えておく）。

## 2. データベース

1. Supabase の画面上部の「Connect」を開き、**Session pooler** の接続文字列をコピーする。
   - 「Direct connection」は IPv6 専用で、Render からはつながらない。
   - 「Transaction pooler」（ポート 6543）は Rails と相性が悪いので使わない。
2. 文字列の `[YOUR-PASSWORD]` を、1 で決めたパスワードに置き換える。
3. Render の Web Service → Environment に追加する。

   | Key | Value |
   |---|---|
   | `DATABASE_URL` | 2 の接続文字列（`postgresql://postgres.xxxx:パスワード@aws-0-ap-northeast-1.pooler.supabase.com:5432/postgres`） |

   Render の PostgreSQL をつないでいて、すでに `DATABASE_URL` があるなら、値を置き換える。
4. Render の Build Command に `bundle exec rails db:migrate` が入っていることを確認する（新しいデータベースにテーブルを作るため）。例:

   ```
   bundle install && bundle exec rails assets:precompile && bundle exec rails db:migrate
   ```

新しいデータベースは空なので、ユーザー登録と管理者の設定はやり直しになります（管理者は `admin:grant`、`DATABASE_URL` を Supabase の接続文字列にして実行）。

## 3. カード画像（Storage）

1. Supabase の Storage → 「New bucket」で、名前 `card-images` のバケットを作る。**Public はオフ**のまま。
2. Storage → Settings（S3 Connection）で S3 接続を有効にし、**Endpoint** と **Region** を控える。
3. 同じ画面の「S3 Access Keys」で新しいキーを作り、**Access key ID** と **Secret access key** を控える（Secret は作ったときしか表示されない）。
4. Render の Environment に追加する。

   | Key | Value |
   |---|---|
   | `ACTIVE_STORAGE_SERVICE` | `supabase` |
   | `SUPABASE_S3_ENDPOINT` | 2 の Endpoint（`https://xxxx.supabase.co/storage/v1/s3`） |
   | `SUPABASE_S3_REGION` | 2 の Region（例: `ap-northeast-1`） |
   | `SUPABASE_S3_ACCESS_KEY_ID` | 3 の Access key ID |
   | `SUPABASE_S3_SECRET_ACCESS_KEY` | 3 の Secret access key |
   | `SUPABASE_S3_BUCKET` | バケット名が `card-images` 以外のときだけ |

`ACTIVE_STORAGE_SERVICE` を入れなければ、今までどおりサーバーのディスクに保存します（手元の開発環境は変わりません）。

## 4. 確認

1. Render でデプロイし直す。
2. ユーザー登録 → 画像付きのカードを作る → カード一覧に画像が出る。
3. Supabase の Storage → `card-images` にファイルが増えている。
4. もう一度デプロイしても、カードと画像が消えていない。
