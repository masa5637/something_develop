require "test_helper"

class CardTest < ActiveSupport::TestCase
  test "duplicate は保存されたコピーを返し、画像も同じ blob を使う" do
    card = cards(:one)
    card.image.attach(io: file_fixture("card.png").open, filename: "card.png", content_type: "image/png")

    copy = card.duplicate
    assert copy.persisted?
    assert_not_equal card.id, copy.id
    assert_equal card.name, copy.name
    assert_equal card.image.blob, copy.image.blob
  end

  test "duplicate は不正なカードなら保存せず errors を持つ" do
    card = cards(:one)
    card.update_column(:attack, 99)
    copy = card.duplicate
    assert_not copy.persisted?
    assert copy.errors.any?
  end

  test "画像の映す部分は 0〜100% と 1〜3 倍の範囲" do
    card = cards(:one)
    card.assign_attributes(image_x: 0, image_y: 100, image_zoom: 3)
    assert card.valid?

    card.assign_attributes(image_x: -1, image_y: 101, image_zoom: 0.5)
    assert_not card.valid?
    assert card.errors.key?(:image_x)
    assert card.errors.key?(:image_y)
    assert card.errors.key?(:image_zoom)
  end

  test "プレイヤーが対象の魔法はダメージと回復だけ" do
    card = Card.new(user: users(:one), name: "試し", card_type: "spell", effect_value: 100)
    %w[enemy_player self_player].each do |target|
      %w[damage heal].each do |action|
        card.assign_attributes(effect_target: target, effect_action: action)
        assert card.valid?, "#{target} / #{action}"
      end
      %w[destroy atk_up atk_down].each do |action|
        card.assign_attributes(effect_target: target, effect_action: action)
        assert_not card.valid?, "#{target} / #{action}"
        assert_includes card.errors.full_messages, "効果は、プレイヤーが対象のときはダメージか回復だけ選べます"
      end
    end

    card.assign_attributes(effect_target: "enemy_monster", effect_action: "destroy")
    assert card.valid?
  end

  test "数値のある効果のマナは数値で決まる（50 ごとに 1）" do
    { 1 => 0, 50 => 0, 51 => 1, 100 => 1, 101 => 2, 150 => 2, 151 => 3, 200 => 3, 201 => 4, 250 => 4, 251 => 5, 300 => 5 }.each do |value, mana|
      %w[damage heal atk_up atk_down].each do |action|
        card = Card.new(card_type: "spell", effect_target: "self_monster", effect_action: action, effect_value: value)
        assert_equal mana, card.cost, "#{action} #{value}"
      end
    end

    # 対象のマナは足される。破壊は数値がなく 3 のまま
    assert_equal 2 + 5, Card.new(card_type: "spell", effect_target: "enemy_all_monster", effect_action: "atk_down", effect_value: 300).cost
    assert_equal 1 + 2, Card.new(card_type: "spell", effect_target: "enemy_player", effect_action: "damage", effect_value: 120).cost
    assert_equal 1 + 3, Card.new(card_type: "spell", effect_target: "enemy_monster", effect_action: "destroy").cost
  end
end
