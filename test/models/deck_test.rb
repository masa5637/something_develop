require "test_helper"

class DeckTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @deck = @user.decks.create!(name: "空のデッキ")
  end

  test "add_card は追加できたら nil を返す" do
    assert_nil @deck.add_card(cards(:one))
    assert_includes @deck.cards, cards(:one)
  end

  test "add_card の3つのルール" do
    @deck.add_card(cards(:one))
    assert_equal :already_in_deck, @deck.add_card(cards(:one))

    2.times { |i| @deck.add_card(create_monster(@user, "大#{i}", tier: 300)) }
    assert_equal :tier_300_limit, @deck.add_card(create_monster(@user, "大2", tier: 300))

    (Deck::MAX_CARDS - @deck.cards.count).times { |i| @deck.add_card(create_monster(@user, "m#{i}")) }
    assert_equal :deck_full, @deck.add_card(create_monster(@user, "あふれ"))
    assert_equal Deck::MAX_CARDS, @deck.cards.count
  end

  test "rule_violations は valid_for_battle? と一致する" do
    assert_equal ["モンスターが5枚未満です", "魔法が5枚未満です"], @deck.rule_violations
    assert_not @deck.valid_for_battle?

    deck = create_battle_deck(@user)
    assert deck.valid_for_battle?
    assert_equal [], deck.rule_violations

    3.times { |i| deck.cards << create_monster(@user, "大#{i}", tier: 300) }
    assert_equal ["300族モンスターが2枚を超えています"], deck.rule_violations
  end
end
