require "test_helper"

# Deck#add_card に移した後も Web の alert / notice とリダイレクトが変わらないこと
class DecksControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:one)
    sign_in @user
    @deck = @user.decks.create!(name: "テスト")
  end

  test "追加できたら notice" do
    post add_card_deck_url(@deck, card_id: cards(:one).id)
    assert_redirected_to edit_deck_url(@deck)
    assert_equal "#{cards(:one).name}を追加しました", flash[:notice]
  end

  test "同じカード" do
    @deck.cards << cards(:one)
    post add_card_deck_url(@deck, card_id: cards(:one).id)
    assert_redirected_to edit_deck_url(@deck)
    assert_equal "すでにデッキに入っています", flash[:alert]
  end

  test "枚数上限" do
    Deck::MAX_CARDS.times { |i| @deck.cards << create_monster(@user, "m#{i}") }
    post add_card_deck_url(@deck, card_id: cards(:one).id)
    assert_redirected_to edit_deck_url(@deck)
    assert_equal "デッキは25枚までです", flash[:alert]
  end

  test "300族は2枚まで" do
    2.times { |i| @deck.cards << create_monster(@user, "大#{i}", tier: 300) }
    post add_card_deck_url(@deck, card_id: create_monster(@user, "大2", tier: 300).id)
    assert_redirected_to edit_deck_url(@deck)
    assert_equal "300族モンスターは2枚までです", flash[:alert]
  end
end
