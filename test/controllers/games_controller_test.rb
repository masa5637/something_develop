require "test_helper"

# Game.join_by_code に移した後も Web の alert とリダイレクトが変わらないこと
class GamesControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @host = create_user("host")
    @guest = create_user("guest")
    @host_deck = create_battle_deck(@host)
    @guest_deck = create_battle_deck(@guest)
    @room = Game.create_room!(user: @host, deck: @host_deck)
  end

  test "コードで参加すると対戦画面へ" do
    sign_in @guest
    post join_room_games_url, params: { room_code: @room.room_code.downcase, deck_id: @guest_deck.id }
    assert_redirected_to game_url(@room)
    assert @room.reload.in_progress?
  end

  test "参加のエラーの alert" do
    sign_in @guest
    post join_room_games_url, params: { room_code: @room.room_code }
    assert_redirected_to lobby_index_url
    assert_equal "デッキを選んでください", flash[:alert]

    bad = @guest.decks.create!(name: "未完成")
    post join_room_games_url, params: { room_code: @room.room_code, deck_id: bad.id }
    assert_equal GamesController::DECK_RULE_MESSAGE, flash[:alert]

    post join_room_games_url, params: { room_code: "ZZZZ", deck_id: @guest_deck.id }
    assert_equal "ルームが見つかりません。コードを確認してください", flash[:alert]

    sign_in @host
    post join_room_games_url, params: { room_code: @room.room_code, deck_id: @host_deck.id }
    assert_redirected_to lobby_index_url
    assert_equal "自分で作った部屋には参加できません", flash[:alert]
  end

  test "対戦画面が表示できる" do
    @room.join!(guest: @guest, deck: @guest_deck)
    sign_in @host
    get game_url(@room)
    assert_response :success
  end

  test "ランダムマッチ: 相手がいなければ「探しています」の画面、いれば対戦画面へ" do
    sign_in @host
    post random_match_games_url, params: { deck_id: @host_deck.id }
    waiting = Game.waiting_matchmaking.find_by!(user_id: @host.id)
    assert_redirected_to game_url(waiting)
    follow_redirect!
    assert_select ".waiting", /対戦相手を探しています/
    assert_select "#room-code", false

    sign_in @guest
    post random_match_games_url, params: { deck_id: @guest_deck.id }
    assert_redirected_to game_url(waiting)
    assert waiting.reload.in_progress?
    assert_equal @guest.id, waiting.guest_id
  end

  test "ランダムマッチのデッキのエラーは部屋の参加と同じ alert" do
    sign_in @guest
    post random_match_games_url
    assert_redirected_to lobby_index_url
    assert_equal "デッキを選んでください", flash[:alert]
  end

  test "ランダムマッチをキャンセルする" do
    sign_in @host
    post random_match_games_url, params: { deck_id: @host_deck.id }
    waiting = Game.waiting_matchmaking.find_by!(user_id: @host.id)
    delete game_url(waiting)
    assert_redirected_to lobby_index_url
    assert_equal "ランダムマッチをやめました", flash[:notice]
    assert_not Game.exists?(waiting.id)
  end

  test "待っている人の poll で待っている印が更新される" do
    sign_in @host
    post random_match_games_url, params: { deck_id: @host_deck.id }
    waiting = Game.waiting_matchmaking.find_by!(user_id: @host.id)
    travel 30.seconds
    get poll_game_url(waiting), as: :json
    assert_response :success
    assert_operator Time.zone.parse(waiting.reload.state["host_seen_at"]), :>, 5.seconds.ago
  end

  test "部屋を閉じる（ルームコード）の notice は今までどおり" do
    sign_in @host
    delete game_url(@room)
    assert_equal "部屋を閉じました", flash[:notice]
  end
end
