require "test_helper"

# ランダムマッチ（Game.random_match!）
class GameRandomMatchTest < ActiveSupport::TestCase
  setup do
    @a = create_user("alice")
    @b = create_user("bob")
    @c = create_user("carol")
    @deck_a = create_battle_deck(@a)
    @deck_b = create_battle_deck(@b)
    @deck_c = create_battle_deck(@c)
  end

  test "相手がいなければ、ルームコードのない待機中の部屋を作る" do
    result = Game.random_match!(user: @a, deck: @deck_a)
    assert_nil result.error
    assert_not result.matched
    game = result.game
    assert game.waiting?
    assert game.matchmaking?
    assert_nil game.room_code
    assert_equal "online", game.mode
    assert_equal @deck_a.id, game.state["host_deck_id"]
  end

  test "待っている人がいれば、その部屋に参加して対戦が始まる" do
    waiting = Game.random_match!(user: @a, deck: @deck_a).game
    result = Game.random_match!(user: @b, deck: @deck_b)

    assert result.matched
    assert_equal waiting.id, result.game.id
    waiting.reload
    assert waiting.in_progress?
    assert_equal @b.id, waiting.guest_id
    assert_not waiting.matchmaking?
    assert_equal "player", waiting.side_for(@a)
    assert_equal "cpu", waiting.side_for(@b)
  end

  test "2人が待っていたら、いちばん古く待っている人とマッチする" do
    first = Game.random_match!(user: @a, deck: @deck_a).game
    travel 2.seconds
    # 2人が同時に待っている状態（ふつうは2人目がすぐ1人目とマッチするので、直接作る）
    second = Game.create!(user: @c, mode: "online", status: "waiting",
                          state: { "host_deck_id" => @deck_c.id, "log" => [], "matchmaking" => true,
                                   "host_seen_at" => Time.current.utc.iso8601 })

    assert_equal first.id, Game.random_match!(user: @b, deck: @deck_b).game.id
    assert second.reload.waiting?
  end

  test "3人目は、マッチ済みの部屋ではなく新しく待つ" do
    Game.random_match!(user: @a, deck: @deck_a)
    Game.random_match!(user: @b, deck: @deck_b)
    third = Game.random_match!(user: @c, deck: @deck_c)
    assert_not third.matched
    assert third.game.waiting?
  end

  test "自分の部屋とはマッチせず、同じ部屋に戻る（デッキは選び直したもの）" do
    other_deck = create_battle_deck(@a, deck_name: "別のデッキ", prefix: "別")
    first = Game.random_match!(user: @a, deck: @deck_a).game
    again = Game.random_match!(user: @a, deck: other_deck)

    assert_not again.matched
    assert_equal first.id, again.game.id
    assert_equal other_deck.id, again.game.state["host_deck_id"]
    assert_equal 1, Game.waiting_matchmaking.where(user_id: @a.id).count
  end

  test "画面を閉じて poll していない部屋（20秒より前）とはマッチしない" do
    stale = Game.random_match!(user: @a, deck: @deck_a).game
    travel 21.seconds
    result = Game.random_match!(user: @b, deck: @deck_b)

    assert_not result.matched
    assert_not_equal stale.id, result.game.id
    assert stale.reload.waiting?
  end

  test "mark_host_seen! で待っている印を更新でき、updated_at（poll の version）は変わらない" do
    game = Game.random_match!(user: @a, deck: @deck_a).game
    travel 15.seconds
    before = game.reload.updated_at
    game.mark_host_seen!
    assert_equal before, game.reload.updated_at

    travel 15.seconds # 最初からは30秒だが、印からは15秒
    assert Game.random_match!(user: @b, deck: @deck_b).matched
  end

  test "ルームコードの部屋とはマッチしない" do
    room = Game.create_room!(user: @a, deck: @deck_a)
    result = Game.random_match!(user: @b, deck: @deck_b)
    assert_not result.matched
    assert room.reload.waiting?
  end

  test "デッキのエラー" do
    assert_equal :deck_required, Game.random_match!(user: @a, deck: nil).error
    bad = @a.decks.create!(name: "未完成")
    assert_equal :deck_invalid, Game.random_match!(user: @a, deck: bad).error
    assert_equal 0, Game.waiting_matchmaking.count
  end
end
