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
end
