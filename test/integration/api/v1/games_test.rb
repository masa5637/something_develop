require "test_helper"

# ロビー（CPU 戦の開始、オンライン部屋、最近の対戦、再開）
class Api::V1::GamesTest < ActionDispatch::IntegrationTest
  setup do
    @host = create_user("host")
    @guest = create_user("guest")
    @host_deck = create_battle_deck(@host)
    @guest_deck = create_battle_deck(@guest)
  end

  test "CPU 戦を開始できる" do
    create_cpu_setup
    post "/api/v1/games", params: { deck_id: @host_deck.id, difficulty: "easy" }, headers: auth_headers(@host), as: :json
    assert_response :created
    game = json["game"]
    assert_equal "cpu", game["mode"]
    assert_equal "in_progress", game["status"]
    assert_equal "あなた", game.dig("me", "name")
    assert_equal "相手プレイヤー", game.dig("opponent", "name")
    assert_equal "CPU", game.dig("opponent", "avatar_label")
    assert_equal Game::HAND_SIZE, game.dig("me", "hand").size
    assert_equal Game::HAND_SIZE, game.dig("opponent", "hand_count")
    assert_not game["opponent"].key?("hand")
  end

  test "難易度が不正なら 422" do
    post "/api/v1/games", params: { deck_id: @host_deck.id, difficulty: "extreme" }, headers: auth_headers(@host), as: :json
    assert_error 422, "invalid_difficulty"
  end

  test "他人のデッキでは 404" do
    post "/api/v1/games", params: { deck_id: @guest_deck.id, difficulty: "easy" }, headers: auth_headers(@host), as: :json
    assert_error :not_found, "not_found"
  end

  test "CPU デッキがなければ 503" do
    post "/api/v1/games", params: { deck_id: @host_deck.id, difficulty: "hard" }, headers: auth_headers(@host), as: :json
    assert_error :service_unavailable, "cpu_deck_missing"
  end

  test "Web と同じく CPU 戦ではデッキのルールをチェックしない" do
    create_cpu_setup
    deck = @host.decks.create!(name: "少ないデッキ")
    deck.cards << create_monster(@host, "1枚だけ")
    post "/api/v1/games", params: { deck_id: deck.id, difficulty: "easy" }, headers: auth_headers(@host), as: :json
    assert_response :created
  end

  test "部屋を作ってコード（小文字・空白付き）で参加する" do
    post "/api/v1/games/rooms", params: { deck_id: @host_deck.id }, headers: auth_headers(@host), as: :json
    assert_response :created
    room = json["game"]
    assert_equal "waiting", room["status"]
    assert_match(/\A[A-Z0-9]{4}\z/, room["room_code"])
    assert_nil room["me"]

    # 待機中の状態をゲスト以外が見ても 404
    get "/api/v1/games/#{room['id']}", headers: auth_headers(@guest)
    assert_response :not_found

    get "/api/v1/games/#{room['id']}/poll", headers: auth_headers(@host)
    assert_equal "waiting", json["status"]

    post "/api/v1/games/rooms/join", params: { room_code: " #{room['room_code'].downcase} ", deck_id: @guest_deck.id },
                                     headers: auth_headers(@guest), as: :json
    assert_response :ok
    assert_equal "in_progress", json.dig("game", "status")
    assert_equal "guest（あなた）", json.dig("game", "me", "name")
    assert_equal "host", json.dig("game", "opponent", "name")
    assert_nil json.dig("game", "room_code")

    get "/api/v1/games/#{room['id']}/poll", headers: auth_headers(@host)
    assert_equal "in_progress", json["status"]
    assert_not_equal room["version"], json["version"]
  end

  test "部屋作成のデッキチェック" do
    post "/api/v1/games/rooms", params: {}, headers: auth_headers(@host), as: :json
    assert_error 422, "deck_required"
    assert_equal "デッキを選んでください", json.dig("error", "message")

    bad = @host.decks.create!(name: "未完成")
    post "/api/v1/games/rooms", params: { deck_id: bad.id }, headers: auth_headers(@host), as: :json
    assert_error 422, "deck_invalid"
    assert_equal GamesController::DECK_RULE_MESSAGE, json.dig("error", "message")
  end

  test "参加のエラー" do
    room = Game.create_room!(user: @host, deck: @host_deck)

    post "/api/v1/games/rooms/join", params: { room_code: room.room_code, deck_id: @host_deck.id },
                                     headers: auth_headers(@host), as: :json
    assert_error 422, "own_room"
    assert_equal "自分で作った部屋には参加できません", json.dig("error", "message")

    post "/api/v1/games/rooms/join", params: { room_code: "ZZZZ", deck_id: @guest_deck.id },
                                     headers: auth_headers(@guest), as: :json
    assert_error :not_found, "room_not_found"
    assert_equal "ルームが見つかりません。コードを確認してください", json.dig("error", "message")

    post "/api/v1/games/rooms/join", params: { room_code: room.room_code }, headers: auth_headers(@guest), as: :json
    assert_error 422, "deck_required"
  end

  test "待機中の部屋を閉じる" do
    room = Game.create_room!(user: @host, deck: @host_deck)
    delete "/api/v1/games/#{room.id}", headers: auth_headers(@host)
    assert_response :no_content
    assert_not Game.exists?(room.id)
  end

  test "対戦中の部屋は閉じられない" do
    room = Game.create_room!(user: @host, deck: @host_deck)
    room.join!(guest: @guest, deck: @guest_deck)
    delete "/api/v1/games/#{room.id}", headers: auth_headers(@host)
    assert_error :conflict, "cannot_close"
    delete "/api/v1/games/#{room.id}", headers: auth_headers(@guest)
    assert_error :conflict, "cannot_close"
  end

  test "current は進行中・待機中の最新を返し、なければ null" do
    get "/api/v1/games/current", headers: auth_headers(@guest)
    assert_response :ok
    assert_nil json["game"]

    room = Game.create_room!(user: @host, deck: @host_deck)
    room.join!(guest: @guest, deck: @guest_deck)
    get "/api/v1/games/current", headers: auth_headers(@guest)
    assert_equal room.id, json.dig("game", "id")
  end

  test "最近の対戦（終了したものだけ、勝敗つき）" do
    create_cpu_setup
    won = Game.start_for(user: @host, deck: @host_deck, difficulty: "easy")
    won.surrender("cpu")
    lost = Game.start_for(user: @host, deck: @host_deck, difficulty: "easy")
    lost.surrender("player")
    Game.start_for(user: @host, deck: @host_deck, difficulty: "easy") # 進行中は含まない

    get "/api/v1/games", headers: auth_headers(@host)
    assert_response :ok
    results = json["games"].to_h { |g| [g["id"], g["result"]] }
    assert_equal({ won.id => "win", lost.id => "lose" }, results)
    assert_equal "相手プレイヤー", json["games"].first["opponent_name"]
    assert_equal %w[difficulty finished_at id mode opponent_name result], json["games"].first.keys.sort
  end

  test "ランダムマッチ: 1人目は 201 で待機、2人目は 200 で対戦開始" do
    post "/api/v1/games/rooms/random", params: { deck_id: @host_deck.id }, headers: auth_headers(@host), as: :json
    assert_response :created
    game = json["game"]
    assert_equal "waiting", game["status"]
    assert_equal true, game["matchmaking"]
    assert_nil game["room_code"]

    post "/api/v1/games/rooms/random", params: { deck_id: @guest_deck.id }, headers: auth_headers(@guest), as: :json
    assert_response :ok
    assert_equal game["id"], json.dig("game", "id")
    assert_equal "in_progress", json.dig("game", "status")
    assert_equal false, json.dig("game", "matchmaking")
    assert_equal @host.username, json.dig("game", "opponent", "name")
  end

  test "ランダムマッチのエラーと、待っている間の poll・キャンセル" do
    post "/api/v1/games/rooms/random", headers: auth_headers(@host), as: :json
    assert_error 422, "deck_required"

    post "/api/v1/games/rooms/random", params: { deck_id: @host_deck.id }, headers: auth_headers(@host), as: :json
    id = json.dig("game", "id")
    travel 30.seconds
    get "/api/v1/games/#{id}/poll", headers: auth_headers(@host)
    assert_response :ok
    assert_operator Time.zone.parse(Game.find(id).state["host_seen_at"]), :>, 5.seconds.ago

    delete "/api/v1/games/#{id}", headers: auth_headers(@host)
    assert_response :no_content
    assert_not Game.exists?(id)
  end
end
