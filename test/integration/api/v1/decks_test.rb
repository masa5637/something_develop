require "test_helper"

class Api::V1::DecksTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @headers = auth_headers(@user)
    @empty = @user.decks.create!(name: "空のデッキ")
  end

  test "CRUD" do
    post "/api/v1/decks", params: { deck: { name: "炎デッキ" } }, headers: @headers, as: :json
    assert_response :created
    id = json.dig("deck", "id")
    assert_equal [], json.dig("deck", "cards")

    get "/api/v1/decks", headers: @headers
    assert_response :ok
    assert_includes json["decks"].map { |d| d["id"] }, id
    assert_not json["decks"].first.key?("cards")

    patch "/api/v1/decks/#{id}", params: { deck: { name: "水デッキ" } }, headers: @headers, as: :json
    assert_response :ok
    assert_equal "水デッキ", json.dig("deck", "name")

    delete "/api/v1/decks/#{id}", headers: @headers
    assert_response :no_content
    assert_not Deck.exists?(id)

    get "/api/v1/decks/#{decks(:two).id}", headers: @headers
    assert_response :not_found
  end

  test "カードの追加・削除と rule_violations" do
    deck = @empty
    card = cards(:one)

    post "/api/v1/decks/#{deck.id}/cards/#{card.id}", headers: @headers
    assert_response :ok
    assert_equal [card.id], json.dig("deck", "card_ids")
    assert_equal 1, json.dig("deck", "monster_count")
    assert_equal false, json.dig("deck", "valid_for_battle")
    assert_equal ["モンスターが5枚未満です", "魔法が5枚未満です"], json.dig("deck", "rule_violations")
    assert_equal card.id, json.dig("deck", "cards", 0, "id")

    delete "/api/v1/decks/#{deck.id}/cards/#{card.id}", headers: @headers
    assert_response :ok
    assert_equal [], json.dig("deck", "card_ids")
  end

  test "他人のカードは 404" do
    post "/api/v1/decks/#{decks(:one).id}/cards/#{cards(:two).id}", headers: @headers
    assert_error :not_found, "not_found"
  end

  test "同じカードは 422 already_in_deck" do
    assert_includes decks(:one).cards, cards(:one) # fixture で入っている
    post "/api/v1/decks/#{decks(:one).id}/cards/#{cards(:one).id}", headers: @headers
    assert_error 422, "already_in_deck"
    assert_equal "すでにデッキに入っています", json.dig("error", "message")
  end

  test "枚数上限は 422 deck_full" do
    deck = @empty
    Deck::MAX_CARDS.times { |i| deck.cards << create_monster(@user, "m#{i}") }
    post "/api/v1/decks/#{deck.id}/cards/#{cards(:one).id}", headers: @headers
    assert_error 422, "deck_full"
    assert_equal "デッキは25枚までです", json.dig("error", "message")
  end

  test "300族は2枚まで 422 tier_300_limit" do
    deck = @empty
    2.times { |i| deck.cards << create_monster(@user, "大#{i}", tier: 300) }
    big = create_monster(@user, "大2", tier: 300)
    post "/api/v1/decks/#{deck.id}/cards/#{big.id}", headers: @headers
    assert_error 422, "tier_300_limit"
    assert_equal "300族モンスターは2枚までです", json.dig("error", "message")
  end

  test "ルールを満たすデッキは valid_for_battle が true" do
    deck = create_battle_deck(@user)
    get "/api/v1/decks/#{deck.id}", headers: @headers
    assert_equal true, json.dig("deck", "valid_for_battle")
    assert_equal [], json.dig("deck", "rule_violations")
    assert_equal 10, json.dig("deck", "cards").size
  end
end
