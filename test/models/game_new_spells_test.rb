require "test_helper"

# 追加した魔法の効果: 吸収・ドロー・再行動・行動不能
class GameNewSpellsTest < ActiveSupport::TestCase
  setup do
    @host = create_user("host")
    @guest = create_user("guest")
    @game = Game.create_room!(user: @host, deck: create_battle_deck(@host))
    @game.join!(guest: @guest, deck: create_battle_deck(@guest))
    @game.reload
    # 2ターン目のホスト（"player"）の手番。手札・場を空にし、マナは十分にする
    @game.state.merge!("turn" => "player", "turn_count" => 2, "player_mana" => 10,
                       "player_hand" => [], "cpu_hand" => [], "player_field" => [], "cpu_field" => [])
    @game.save!
  end

  def give(card)
    @game.state["player_hand"] << card.id
    card
  end

  def put_on_field(side, card, **extra)
    entry = { "card_id" => card.id, "current_hp" => card.tier, "attacked" => false, "atk_bonus" => 0 }.merge(extra.transform_keys(&:to_s))
    @game.state["#{side}_field"] << entry
    entry
  end

  test "吸収: 相手プレイヤーにダメージを与え、同じだけ自分の HP が回復する" do
    @game.state.merge!("player_hp" => 1500, "cpu_hp" => 2000)
    spell = give(create_spell(@host, "吸血", target: "enemy_player", action: "drain", value: 200))

    @game.select_spell("player", spell.id)

    assert_equal 1800, @game.hp_of("cpu")
    assert_equal 1700, @game.hp_of("player")
  end

  test "吸収: モンスターから吸えるのは残り HP まで。倒せばマナ +1" do
    @game.state["player_hp"] = 1000
    put_on_field("cpu", create_monster(@guest, "小鬼", tier: 100))
    spell = give(create_spell(@host, "吸血", target: "enemy_monster", action: "drain", value: 300)) # 1 + 5 + 1 = 7マナ

    @game.select_spell("player", spell.id)
    @game.confirm_spell_target("player", 0)

    assert_empty @game.state["cpu_field"]
    assert_equal 1100, @game.hp_of("player") # 100 だけ回復
    assert_equal 10 - 7 + 1, @game.mana_of("player")
  end

  test "吸収で HP は上限を超えない" do
    @game.state["player_hp"] = Game::PLAYER_START_HP - 50
    spell = give(create_spell(@host, "吸血", target: "enemy_player", action: "drain", value: 200))

    @game.select_spell("player", spell.id)

    assert_equal Game::PLAYER_START_HP, @game.hp_of("player")
  end

  test "ドロー: 選んだ枚数だけ引く。山札が足りなければ引けるだけ" do
    @game.state["player_deck"] = @game.state["player_deck"].first(5)
    spell = give(create_spell(@host, "閃き", target: "self_player", action: "draw", value: 3))

    @game.select_spell("player", spell.id)

    assert_equal 3, @game.hand_count("player")
    assert_equal 2, @game.deck_count("player")

    @game.state["player_deck"] = @game.state["player_deck"].first(1)
    spell = give(create_spell(@host, "閃き2", target: "self_player", action: "draw", value: 3))
    @game.select_spell("player", spell.id)
    assert_equal 4, @game.hand_count("player")
    assert_equal 0, @game.deck_count("player")
  end

  test "再行動: 攻撃済みのモンスターがもう一度攻撃できる" do
    put_on_field("player", create_monster(@host, "剣士", tier: 100, attack: 100), attacked: true)
    spell = give(create_spell(@host, "鼓舞", target: "self_monster", action: "reattack", value: nil))

    @game.select_spell("player", spell.id)
    @game.confirm_spell_target("player", 0)
    assert_equal false, @game.state["player_field"][0]["attacked"]

    @game.attack("player", 0)
    assert_equal Game::CPU_START_HP - 100, @game.hp_of("cpu")
  end

  test "行動不能: 持ち主のターンを選んだ数だけ攻撃できない" do
    put_on_field("cpu", create_monster(@guest, "小鬼", tier: 100, attack: 100))
    spell = give(create_spell(@host, "金縛り", target: "enemy_all_monster", action: "stun", value: 2))

    @game.select_spell("player", spell.id)
    assert_equal 2, @game.field_monsters("cpu").first[:stunned]

    # 相手の1ターン目: 攻撃できない
    @game.end_turn("player")
    hp = @game.hp_of("player")
    @game.select_attacker("cpu", 0)
    @game.attack("cpu", 0)
    assert_equal hp, @game.hp_of("player")
    @game.end_turn("cpu")
    assert_equal 1, @game.field_monsters("cpu").first[:stunned]

    # 相手の2ターン目もまだ攻撃できない
    @game.end_turn("player")
    @game.attack("cpu", 0)
    assert_equal hp, @game.hp_of("player")
    @game.end_turn("cpu")
    assert_equal 0, @game.field_monsters("cpu").first[:stunned]

    # 3ターン目には攻撃できる
    @game.end_turn("player")
    @game.attack("cpu", 0)
    assert_equal hp - 100, @game.hp_of("player")
  end

  test "行動不能: CPU のモンスターも攻撃しない。CPU のターンが終わると残りが減る" do
    create_cpu_setup
    game = Game.start_for(user: @host, deck: create_battle_deck(@host, deck_name: "CPU戦"), difficulty: "easy")
    monster = create_monster(@guest, "小鬼", tier: 100, attack: 100)
    game.state.merge!("turn" => "cpu", "turn_count" => 3, "cpu_phase" => "attack", "cpu_hand" => [],
                      "player_field" => [], "player_hp" => 2000,
                      "cpu_field" => [{ "card_id" => monster.id, "current_hp" => 100, "attacked" => false, "atk_bonus" => 0, "stunned" => 1 }])
    game.save!

    game.cpu_step until game.turn == "player"

    assert_equal 2000, game.hp_of("player")
    assert_equal 0, game.field_monsters("cpu").first[:stunned]
  end
end
