require "test_helper"

class CardsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include ModerationHelper

  setup do
    sign_in users(:one)
    @card = cards(:one)
  end

  test "should get index" do
    get cards_url
    assert_response :success
  end

  test "should get new" do
    get new_card_url
    assert_response :success
  end

  test "should create card" do
    assert_difference -> { Card.count } => 1 do
      post cards_url, params: { card: { name: "炎の竜", card_type: "monster", tier: 200, attack: 120, defense: 80 } }
    end
    assert_redirected_to cards_url
    assert_equal "カードを作成しました", flash[:notice]
  end

  test "should get edit" do
    get edit_card_url(@card)
    assert_response :success
  end

  test "should update card" do
    patch card_url(@card), params: { card: { name: "改名" } }
    assert_redirected_to cards_url
    assert_equal "改名", @card.reload.name
  end

  test "should destroy card" do
    assert_difference -> { Card.count } => -1 do
      delete card_url(@card)
    end
    assert_equal "カードを削除しました", flash[:notice]
  end

  test "should duplicate card" do
    assert_difference -> { Card.count } => 1 do
      post duplicate_card_url(@card)
    end
    assert_equal "「#{@card.name}」をコピーしました", flash[:notice]
  end

  test "ログインしていなければログイン画面へ" do
    sign_out users(:one)
    get cards_url
    assert_redirected_to new_user_session_url
  end

  test "AI が不適切と判定した画像では作成できずフォームにエラーが出る" do
    with_moderation(FakeModerationClient.rejecting) do
      assert_no_difference -> { Card.count } do
        post cards_url, params: { card: { name: "炎の竜", card_type: "monster", tier: 200, attack: 120, defense: 80,
                                          image: fixture_file_upload("card.png", "image/png") } }
      end
      assert_response :unprocessable_entity
      assert_includes response.body, "不適切な内容が含まれている可能性があるため使えません"
    end
  end

  test "画像の映す部分を保存できる" do
    patch card_url(@card), params: { card: { image_x: "25.5", image_y: "70", image_zoom: "1.6" } }
    assert_redirected_to cards_url
    @card.reload
    assert_equal [25.5, 70.0, 1.6], [@card.image_x, @card.image_y, @card.image_zoom]
  end
end
