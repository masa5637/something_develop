# ARCANA: iOS 版のための API と、Web 版の新デザイン

masa さんへ。このフォルダには、ARCANA の次の 2 つの作業に必要な資料がすべて入っています。
どちらも、このリポジトリのフォルダで Claude Code を起動して、下のプロンプトを貼り付けるだけで始められます。

| 順番 | 作業 | 目的 | 資料 |
|---|---|---|---|
| 1（優先） | JSON API（`/api/v1`）の追加 | iOS ネイティブ版（SwiftUI）がサーバーとつながるようにする | `api/masa-api-v1-ja.md` |
| 2 | Web 版の見た目を新デザインに合わせる | iOS 版と同じデザインシステムにそろえる | `design/` |

**1 と 2 は別々のブランチ・別々の PR にしてください。** API を先に出せば、iOS 側の開発を待たせずに進められます。
どちらも既存のゲームのルールや動作は変えません。

---

## フォルダの中身

```text
docs/arcana/
  README.ja.md              このファイル
  api/
    masa-api-v1-ja.md       API の仕様と、Claude Code に貼るプロンプト（3章）
  design/
    web-tokens.css          色・文字・角丸・部品・バトル演出の CSS（コメントは日本語）
    arcana-icons.svg        オリジナルのアイコン（記号や絵文字の代わり）
    fundamentos/            色・文字・デザインのルール
    componentes/            ボタン、入力欄、カード、ヘッダーなどの部品
    web/                    Web 版の画面 W01〜W12（1440px 幅）
    web-batalha/            Web 版のバトル画面と演出 WB01〜WB05
    ios/                    iOS 版の画面 01〜18（API が何を返す必要があるかの参考）
    ios-batalha/            iOS 版のバトル画面と演出 B01〜B11
```

画像はすべて 2 倍サイズの PNG です。Claude Code は PNG を画像として読めるので、画面をそのまま見て実装できます。

---

## 作業 1: API の追加（先にお願いします）

1. `api/masa-api-v1-ja.md` の **2章のチェックリスト** を読んで、決める項目を確認してください（迷うものは「おすすめ」のままで大丈夫です）。
2. 同じファイルの **3章のプロンプト**（````text で囲まれたブロック）を丸ごとコピーして、Claude Code に貼り付けてください。
3. Claude Code が `feature/api-v1` ブランチを作り、API を追加し、テストを通して PR を作ります。`main` へのマージは masa さんが確認してから行ってください。
4. PR ができたら、4章に書いてある内容を iOS 側に教えてください。

---

## 作業 2: Web 版を新デザインに合わせる

API の PR を出したあとに、次のプロンプトを Claude Code に貼り付けてください。

````text
あなたはこの Rails アプリ（ARCANA: カードバトルゲーム）の Web 版の見た目を、新しいデザインに合わせて作り直します。
ゲームのルール、コントローラーの処理、ルート、表示するデータ、日本語のメッセージ（alert / notice）は変えません。変えるのは見た目（CSS とビューの HTML 構造）だけです。
分からない点や、デザインどおりにするとデータや動作を変える必要がある点があれば、作業を止めて私（masa）に質問してください。

# 0. 準備

1. `git checkout main && git pull` のあと `git checkout -b feature/web-redesign`。
2. 次の資料をすべて読む:
   - `docs/arcana/design/web-tokens.css`（色・文字・部品・演出。最後のコメント「今のクラスとの対応」も読む）
   - `docs/arcana/design/fundamentos/` と `docs/arcana/design/componentes/` の PNG（デザインのルールと部品）
   - `docs/arcana/design/web/` と `docs/arcana/design/web-batalha/` の PNG（目標の画面）
   - `docs/arcana/design/arcana-icons.svg`（アイコン）
3. 今の実装を読む: `app/assets/stylesheets/application.css`、`app/views/layouts/application.html.erb`、`app/views/` 以下のビュー。

# 1. デザインのルール（必ず守る）

- 光（glow）とグラデーションはボタン・パネル・背景に使わない。光はバトルの演出の中だけ。
- ⚔ ◆ ✦ ☰ などの記号や絵文字は使わない。`arcana-icons.svg` のアイコンか、漢字のルーン（竜・騎・雷・癒・機・対・戦 など）を使う。
- 画面タイトルとパネルの見出しは明朝体（`--font-serif`）。小さなラベルは金色で字間を広く（`.ds-label`）。
- 角丸は小さく（ボタン 4px、カード 6px、パネル 8px）。丸いピル型のボタンは使わない。
- カードは二重枠、金の L 字の角飾り、絵の部分に斜線のテクスチャ（`.ds-card`）。
- 主役のパネル（ホームの「対戦する」など）だけ `.ds-panel--hero` と漢字の透かし（`.ds-watermark`）を使う。

# 2. 進め方

1. `docs/arcana/design/web-tokens.css` を `app/assets/stylesheets/arcana-tokens.css` としてコピーし、`application.css` より先に読み込む。`arcana-icons.svg` は `public/` か `app/assets/images/` に置く。
2. 既存のクラスの色・フォント・角丸を、トークンの変数（`var(--gold)` など）に置き換える。CSS の最後にある「今のクラスとの対応」を目安にする。既存のクラス名は、JavaScript や Turbo が使っている可能性があるので、消さずに残してスタイルだけ変える。
3. 画面ごとに、PNG と見比べながらビューを直す。1 画面ずつコミットする。対応の目安:

   | デザイン | 今のファイル |
   |---|---|
   | W01 ログイン | `app/views/devise/sessions/new.html.erb` |
   | W02 新規登録 | `app/views/devise/registrations/new.html.erb` |
   | W03 ホーム | `app/views/home/index.html.erb` |
   | W04 設定 | `app/views/devise/registrations/edit.html.erb` |
   | W05 CPU対戦 / W06 オンライン対戦 | `app/views/lobby/index.html.erb` |
   | W07 対戦相手を待機中 | `app/views/games/waiting.html.erb` |
   | W08 マイカード | `app/views/cards/index.html.erb` |
   | W09 / W10 カード作成 | `app/views/cards/new.html.erb`、`edit.html.erb` |
   | W11 マイデッキ | `app/views/decks/index.html.erb` |
   | W12 デッキ編集 | `app/views/decks/edit.html.erb`、`new.html.erb`、`_mini_card.html.erb` |
   | WB01〜WB05 バトル | `app/views/games/show.html.erb` と `_field_card`、`_cost`、`_deck_counts`、`_poll` |
   | ヘッダー | `app/views/layouts/application.html.erb` |

   デザインにあって今のアプリにないデータ（例: ホームの「あなたの記録」の勝敗数、最近の対戦）は、勝手に作らない。まず私に確認する。すぐに出せない場合は、その部分を表示しないでレイアウトだけ合わせる。
4. バトルの演出: サーバーが返す `last_event` の type（summon / attack / direct）に合わせて、`web-tokens.css` の `.fx-*` クラスを付ける。`prefers-reduced-motion` の設定もそのまま残す。
5. フォント: デザインは Hiragino 系です。Windows や Android でも近い見た目になるように、CSS の代替フォント（Noto Sans JP / Noto Serif JP）を残す。今の Cinzel / Crimson Pro は、ロゴ「ARCANA」以外では使わない。

# 3. 確認

1. `docker compose exec web bundle exec rails test` がすべて通ること。
2. ブラウザで確認: ログイン、新規登録、カード作成（モンスターと魔法）、デッキ編集（ルール違反の alert を含む）、CPU 戦の開始と数ターン、部屋の作成と参加、勝敗の画面。動作とメッセージが変わっていないこと。
3. 横幅 1440px と 390px（スマホ）の両方で、文字のはみ出しや重なりがないこと。
4. `feature/web-redesign` を push し、`main` 向けの PR を作る。マージはしない。PR の説明に、直した画面の一覧、デザインどおりにできなかった部分とその理由、私が決める必要がある点を書く。
````

---

## デザインの元データについて

デザインは FigCraft で作っています。元ファイルが必要なとき、デザインを変えてほしいとき、デザインと違う動きにしたいときは、iOS 側に連絡してください。このフォルダの PNG と CSS を更新して、またこのフォルダに入れます。
