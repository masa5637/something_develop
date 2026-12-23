require "test_helper"

class CardsHelperTest < ActionView::TestCase
  test "中心の点と拡大率を style にする" do
    card = Card.new(image_x: 20, image_y: 75.5, image_zoom: 1.8)
    assert_equal "object-position: 20.0% 75.5%; transform: scale(1.8); transform-origin: 20.0% 75.5%;",
                 card_image_style(card)
  end

  test "初期値は真ん中・等倍" do
    assert_equal "object-position: 50.0% 50.0%; transform: scale(1.0); transform-origin: 50.0% 50.0%;",
                 card_image_style(Card.new)
  end
end
