require "test_helper"

class Api::V1::RulesTest < ActionDispatch::IntegrationTest
  test "モデルの定数をそのまま返す（認証不要）" do
    get "/api/v1/rules"
    assert_response :ok
    assert_equal Card::TIERS, json.dig("card", "tiers")
    assert_equal 5, json.dig("card", "monster_costs", "300")
    assert_equal Deck::MAX_CARDS, json.dig("deck", "max_cards")
    assert_equal Game::COST_REFUND_RATE, json.dig("game", "cost_refund_rate")
    assert_equal [{ "key" => "easy", "label" => "弱" }, { "key" => "mid", "label" => "中" }, { "key" => "hard", "label" => "強" }],
                 json["difficulties"]
  end
end
