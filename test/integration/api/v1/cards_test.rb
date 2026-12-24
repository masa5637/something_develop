require "test_helper"

class Api::V1::CardsTest < ActionDispatch::IntegrationTest
  include ModerationHelper

  setup do
    @user = users(:one)
    @headers = auth_headers(@user)
  end

  test "一覧と詳細は自分のカードだけ" do
    get "/api/v1/cards", headers: @headers
    assert_response :ok
    assert_equal [cards(:one).id], json["cards"].map { |c| c["id"] }

    get "/api/v1/cards/#{cards(:one).id}", headers: @headers
    assert_response :ok
    assert_equal 1, json.dig("card", "cost")
    assert_nil json.dig("card", "image_url")

    get "/api/v1/cards/#{cards(:two).id}", headers: @headers
    assert_error :not_found, "not_found"
  end

  test "モンスターを作る" do
    post "/api/v1/cards", params: { card: { name: "炎の竜", card_type: "monster", tier: 200, attack: 120, defense: 80 } },
                          headers: @headers, as: :json
    assert_response :created
    assert_equal 3, json.dig("card", "cost")
    assert_nil json.dig("card", "effect_description")
  end

  test "魔法を作ると effect_description が入り、ステータスは null" do
    post "/api/v1/cards", params: { card: { name: "火球", card_type: "spell", effect_target: "enemy_player",
                                            effect_action: "damage", effect_value: 200 } }, headers: @headers, as: :json
    assert_response :created
    assert_equal "相手プレイヤー（HP）に200のダメージを与える", json.dig("card", "effect_description")
    assert_nil json.dig("card", "tier")
    assert_equal 1 + 3, json.dig("card", "cost") # 相手プレイヤー 1 ＋ ダメージ 200 は 3
  end

  test "ルール違反は 422 でモデルのメッセージが返る" do
    post "/api/v1/cards", params: { card: { name: "竜", card_type: "monster", tier: 200, attack: 120, defense: 70 } },
                          headers: @headers, as: :json
    assert_error 422, "validation_failed"
    assert_includes json.dig("error", "details", "messages"), "攻撃力と防御力の合計は200族と一致させてください（現在: 190）"
  end

  test "card キーがなければ 422 parameter_missing" do
    post "/api/v1/cards", params: { foo: 1 }.to_json, headers: @headers.merge("Content-Type" => "application/json")
    assert_error 422, "parameter_missing"
  end

  test "multipart で画像を付けると image_url が返る" do
    post "/api/v1/cards", params: { card: { name: "絵付き", card_type: "monster", tier: 100, attack: 60, defense: 40,
                                            image: fixture_file_upload("card.png", "image/png") } }, headers: @headers
    assert_response :created
    assert_match %r{\Ahttp://www\.example\.com/rails/active_storage/blobs/}, json.dig("card", "image_url")
  end

  test "APP_HOST があれば画像 URL のホストに使う" do
    ENV["APP_HOST"] = "arcana.example.jp"
    post "/api/v1/cards", params: { card: { name: "絵付き", card_type: "monster", tier: 100, attack: 60, defense: 40,
                                            image: fixture_file_upload("card.png", "image/png") } }, headers: @headers
    assert_match %r{\Ahttps://arcana\.example\.jp/rails/active_storage/blobs/}, json.dig("card", "image_url")
  ensure
    ENV.delete("APP_HOST")
  end

  test "画像の形式が違えば 422 invalid_image" do
    post "/api/v1/cards", params: { card: { name: "x", card_type: "monster", tier: 100, attack: 60, defense: 40,
                                            image: fixture_file_upload("card.txt", "text/plain") } }, headers: @headers
    assert_error 422, "invalid_image"
  end

  test "更新と削除（デッキからも消える）" do
    card = cards(:one)
    assert_includes decks(:one).cards, card # fixture で入っている

    patch "/api/v1/cards/#{card.id}", params: { card: { name: "改名" } }, headers: @headers, as: :json
    assert_response :ok
    assert_equal "改名", json.dig("card", "name")

    patch "/api/v1/cards/#{card.id}", params: { card: { attack: 99 } }, headers: @headers, as: :json
    assert_error 422, "validation_failed"

    delete "/api/v1/cards/#{card.id}", headers: @headers
    assert_response :no_content
    assert_not Card.exists?(card.id)
    assert_equal 0, decks(:one).cards.count

    delete "/api/v1/cards/#{cards(:two).id}", headers: @headers
    assert_response :not_found
  end

  test "duplicate で画像ごとコピーされる" do
    card = cards(:one)
    card.image.attach(fixture_file_upload("card.png", "image/png"))

    assert_difference -> { @user.cards.count } => 1 do
      post "/api/v1/cards/#{card.id}/duplicate", headers: @headers
    end
    assert_response :created
    assert_equal card.name, json.dig("card", "name")
    assert json.dig("card", "image_url").present?
    assert_not_equal card.id, json.dig("card", "id")
  end

  test "AI が不適切と判定した画像は 422 validation_failed" do
    with_moderation(FakeModerationClient.rejecting) do
      assert_no_difference -> { Card.count } do
        post "/api/v1/cards", params: { card: { name: "x", card_type: "monster", tier: 100, attack: 60, defense: 40,
                                                image: fixture_file_upload("card.png", "image/png") } }, headers: @headers
      end
      assert_error 422, "validation_failed"
      assert json.dig("error", "details", "fields", "image").present?
    end
  end

  test "画像の映す部分を受け取り、image_focus で返す" do
    patch "/api/v1/cards/#{cards(:one).id}", params: { card: { image_x: 10, image_y: 90, image_zoom: 2 } }, headers: @headers, as: :json
    assert_response :ok
    assert_equal({ "x" => 10.0, "y" => 90.0, "zoom" => 2.0 }, json.dig("card", "image_focus"))

    patch "/api/v1/cards/#{cards(:one).id}", params: { card: { image_zoom: 5 } }, headers: @headers, as: :json
    assert_error 422, "validation_failed"
  end
end
