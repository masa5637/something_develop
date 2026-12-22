require "test_helper"

# 対戦中の操作と、不正防止（相手に見せない情報）
class Api::V1::BattleTest < ActionDispatch::IntegrationTest
  setup do
    @host = create_user("host")
    @guest = create_user("guest")
    @host_deck = create_battle_deck(@host)
    @guest_deck = create_battle_deck(@guest, prefix: "秘密")
    create_cpu_setup
  end

  def cpu_game(turn: "player")
    force_turn(Game.start_for(user: @host, deck: @host_deck, difficulty: "easy"), turn)
  end

  def online_game(turn: "player")
    game = Game.create_room!(user: @host, deck: @host_deck)
    game.join!(guest: @guest, deck: @guest_deck)
    force_turn(game, turn)
  end

  # 手札のモンスターを1枚返す。最初の手札はランダムで魔法だけのこともあるので、
  # そのときは山札のモンスターと手札の1枚を入れ替える（枚数は変えない）
  def monster_in_hand(game, side)
    hand = game.state["#{side}_hand"]
    found = hand.map { |id| Card.find(id) }.find(&:monster?)
    return found if found

    deck = game.state["#{side}_deck"]
    monster_id = deck.find { |id| Card.find(id).monster? }
    deck[deck.index(monster_id)] = hand[0]
    hand[0] = monster_id
    game.save!
    Card.find(monster_id)
  end

  test "play_card でコストが減り場に出る" do
    game = cpu_game
    card = monster_in_hand(game, "player")
    before_cost = game.cost_of("player")

    post "/api/v1/games/#{game.id}/play_card", params: { card_id: card.id }, headers: auth_headers(@host), as: :json
    assert_response :ok
    me = json.dig("game", "me")
    assert_equal before_cost - card.cost, me["cost"]
    assert_equal card.id, me.dig("field", 0, "card", "id")
    assert_equal card.tier, me.dig("field", 0, "max_hp")
    assert_equal({ "type" => "summon", "actor" => "me", "index" => 0, "target" => nil }, json.dig("game", "last_event"))
  end

  test "手番でない操作は 409 not_your_turn" do
    game = cpu_game(turn: "cpu")
    post "/api/v1/games/#{game.id}/end_turn", headers: auth_headers(@host)
    assert_error :conflict, "not_your_turn"
  end

  test "終わった対戦の操作は 409 game_not_in_progress" do
    game = cpu_game
    game.surrender("player")
    post "/api/v1/games/#{game.id}/end_turn", headers: auth_headers(@host)
    assert_error :conflict, "game_not_in_progress"
  end

  test "必須パラメータがなければ 422（手番のチェックの後）" do
    game = cpu_game
    post "/api/v1/games/#{game.id}/play_card", headers: auth_headers(@host)
    assert_error 422, "parameter_missing"

    post "/api/v1/games/#{game.id}/play_card", params: { card_id: "abc" }, headers: auth_headers(@host), as: :json
    assert_error 422, "parameter_invalid"

    force_turn(game, "cpu")
    post "/api/v1/games/#{game.id}/play_card", headers: auth_headers(@host)
    assert_error :conflict, "not_your_turn"
  end

  test "end_turn で CPU の手番になり、cpu_step で CPU が進む" do
    game = cpu_game
    post "/api/v1/games/#{game.id}/end_turn", headers: auth_headers(@host)
    assert_response :ok
    assert_equal false, json.dig("game", "is_my_turn")
    assert_equal true, json.dig("game", "cpu_turn")

    get "/api/v1/games/#{game.id}/poll", headers: auth_headers(@host)
    assert_equal({ "is_my_turn" => false, "cpu_turn" => true, "status" => "in_progress" }, json.except("version"))

    turn_count = game.reload.state["turn_count"]
    20.times do
      post "/api/v1/games/#{game.id}/cpu_step", headers: auth_headers(@host)
      assert_response :ok
      break unless json.dig("game", "cpu_turn")
    end
    assert_equal true, json.dig("game", "is_my_turn")
    assert_operator json.dig("game", "turn_count"), :>, turn_count
  end

  test "オンライン戦では cpu_step は 422" do
    game = online_game
    post "/api/v1/games/#{game.id}/cpu_step", headers: auth_headers(@host)
    assert_error 422, "not_cpu_game"
  end

  test "surrender で finished と winner" do
    game = online_game(turn: "player")
    post "/api/v1/games/#{game.id}/surrender", headers: auth_headers(@guest) # 相手の手番でも降参できる
    assert_response :ok
    assert_equal "finished", json.dig("game", "status")
    assert_equal "opponent", json.dig("game", "winner")

    get "/api/v1/games/#{game.id}", headers: auth_headers(@host)
    assert_equal "me", json.dig("game", "winner")
  end

  test "winner は終わるまで null" do
    game = cpu_game
    get "/api/v1/games/#{game.id}", headers: auth_headers(@host)
    assert_nil json.dig("game", "winner")
  end

  test "参加者以外は 404" do
    game = online_game
    stranger = create_user("stranger")
    get "/api/v1/games/#{game.id}", headers: auth_headers(stranger)
    assert_error :not_found, "not_found"
    post "/api/v1/games/#{game.id}/end_turn", headers: auth_headers(stranger)
    assert_error :not_found, "not_found"
  end

  # ---- 不正防止 ----

  test "相手の手札・山札・state を返さない" do
    game = online_game
    get "/api/v1/games/#{game.id}", headers: auth_headers(@host)
    assert_response :ok

    keys = all_keys_in(json)
    assert_not_includes keys, "state"
    assert_not_includes keys, "player_hand"
    assert_not_includes keys, "cpu_hand"
    assert_not_includes keys, "player_deck"
    assert_not_includes keys, "cpu_deck"
    assert_not json.dig("game", "opponent").key?("hand")

    hidden = game.state["cpu_hand"] + game.state["cpu_deck"] + game.state["player_deck"]
    assert_empty card_ids_in(json) & hidden
    assert_not_includes response.body, "秘密"
  end

  test "相手がドローしたカード名はログに出ない" do
    game = online_game(turn: "player")
    game.update!(state: game.state.merge("turn_count" => 2))

    post "/api/v1/games/#{game.id}/end_turn", headers: auth_headers(@host)
    assert_response :ok
    assert_includes json.dig("game", "log"), "相手はカードをドローした"
    assert_not_includes response.body, "秘密"

    # 引いた本人には名前が見える
    get "/api/v1/games/#{game.id}", headers: auth_headers(@guest)
    assert json.dig("game", "log").any? { |l| l.start_with?("あなたは秘密") && l.end_with?("をドローした") }
  end

  test "pending は自分の手番の時だけ返す" do
    game = online_game(turn: "cpu")
    spell_id = game.state["cpu_hand"].find { |id| Card.find(id).spell? } || begin
      id = @guest_deck.cards.find(&:spell?).id
      game.state["cpu_hand"] << id
      id
    end
    game.state["pending_spell_id"] = spell_id
    game.state["pending_attacker_index"] = 0
    game.save!

    get "/api/v1/games/#{game.id}", headers: auth_headers(@host)
    assert_equal({ "spell" => nil, "spell_target" => nil, "attacker_index" => nil }, json.dig("game", "pending"))
    assert_not_includes card_ids_in(json), spell_id

    get "/api/v1/games/#{game.id}", headers: auth_headers(@guest)
    assert_equal spell_id, json.dig("game", "pending", "spell", "id")
    assert_equal 0, json.dig("game", "pending", "attacker_index")
    assert json.dig("game", "me", "hand").none? { |h| h["playable"] }
  end

  test "ルームコードは待機中のホストにだけ返す" do
    room = Game.create_room!(user: @host, deck: @host_deck)
    get "/api/v1/games/#{room.id}", headers: auth_headers(@host)
    assert_equal room.room_code, json.dig("game", "room_code")
  end

  test "攻撃の流れ（select_attacker → confirm_attack_target）" do
    game = online_game(turn: "player")
    mine = monster_in_hand(game, "player")
    theirs = monster_in_hand(game, "cpu")
    game.state["turn_count"] = 3
    game.state["player_field"] = [{ "card_id" => mine.id, "current_hp" => mine.tier, "attacked" => false, "atk_bonus" => 0 }]
    game.state["cpu_field"] = [{ "card_id" => theirs.id, "current_hp" => theirs.tier, "attacked" => false, "atk_bonus" => 0 }]
    game.save!

    post "/api/v1/games/#{game.id}/select_attacker", params: { attacker_index: 0 }, headers: auth_headers(@host), as: :json
    assert_equal 0, json.dig("game", "pending", "attacker_index")

    post "/api/v1/games/#{game.id}/confirm_attack_target", params: { target_index: 0 }, headers: auth_headers(@host), as: :json
    assert_response :ok
    assert_nil json.dig("game", "pending", "attacker_index")
    assert_equal "attack", json.dig("game", "last_event", "type")
    assert_equal true, json.dig("game", "me", "field", 0, "attacked")

    get "/api/v1/games/#{game.id}", headers: auth_headers(@guest)
    assert_equal "opponent", json.dig("game", "last_event", "actor")
  end
end
