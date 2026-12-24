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

  test "効果ごとに選べる対象が決まっている" do
    card = Card.new(user: users(:one), name: "試し", card_type: "spell", effect_value: 1)
    allowed = {
      "enemy_player" => %w[damage heal drain],
      "self_player"  => %w[damage heal draw],
      "self_monster" => %w[destroy damage heal atk_up atk_down reattack],
      "enemy_monster" => %w[destroy damage heal atk_up atk_down drain stun],
      "enemy_all_monster" => %w[destroy damage heal atk_up atk_down stun]
    }
    allowed.each do |target, actions|
      Card::EFFECT_ACTIONS.each_key do |action|
        card.assign_attributes(effect_target: target, effect_action: action)
        if actions.include?(action)
          assert card.valid?, "#{target} / #{action}: #{card.errors.full_messages}"
        else
          assert_not card.valid?, "#{target} / #{action}"
          assert_includes card.errors.full_messages, "効果は、選んだ対象には使えません"
        end
      end
    end
  end

  test "ドローの枚数と行動不能のターン数は 1〜3" do
    card = Card.new(user: users(:one), name: "試し", card_type: "spell", effect_target: "self_player", effect_action: "draw", effect_value: 3)
    assert card.valid?
    card.effect_value = 4
    assert_not card.valid?
    card.assign_attributes(effect_target: "enemy_monster", effect_action: "stun", effect_value: 0)
    assert_not card.valid?
  end

  test "新しい効果のマナと説明文" do
    {
      ["self_player", "draw", 2] => [2, "カードを2枚引く"],
      ["enemy_all_monster", "stun", 3] => [2 + 3, "相手モンスター全体を3ターン行動不能にする"],
      ["self_monster", "reattack", nil] => [2, "自分のモンスター1体をもう一度攻撃できるようにする"],
      ["enemy_player", "drain", 120] => [1 + 2 + 1, "相手プレイヤー（HP）に120のダメージを与え、同じだけ自分のHPを回復する"]
    }.each do |(target, action, value), (mana, text)|
      card = Card.new(card_type: "spell", effect_target: target, effect_action: action, effect_value: value)
      assert_equal mana, card.cost, action
      assert_equal text, card.effect_description
    end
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
