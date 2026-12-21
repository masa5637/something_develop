require "test_helper"

class GameTest < ActiveSupport::TestCase
  setup do
    @host = create_user("host")
    @guest = create_user("guest")
    @host_deck = create_battle_deck(@host)
    @guest_deck = create_battle_deck(@guest)
    @room = Game.create_room!(user: @host, deck: @host_deck)
  end

  test "join_by_code で参加できる（小文字・空白も可）" do
    result = Game.join_by_code(code: " #{@room.room_code.downcase} ", guest: @guest, deck: @guest_deck)
    assert_nil result.error
    assert_equal @room.id, result.game.id
    assert @room.reload.in_progress?
    assert_equal @guest.id, @room.guest_id
  end

  test "join_by_code のエラー" do
    assert_equal :deck_required, Game.join_by_code(code: @room.room_code, guest: @guest, deck: nil).error
    assert_equal :deck_invalid, Game.join_by_code(code: @room.room_code, guest: @guest, deck: decks(:one)).error
    assert_equal :room_not_found, Game.join_by_code(code: "ZZZZ", guest: @guest, deck: @guest_deck).error
    assert_equal :own_room, Game.join_by_code(code: @room.room_code, guest: @host, deck: @host_deck).error
    assert @room.reload.waiting?
  end
end
