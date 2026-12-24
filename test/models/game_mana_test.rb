require "test_helper"

# 魔法はマナで発動する。マナは 1 から始まり、毎ターン +1、モンスターを倒すと +1（最大 10）
class GameManaTest < ActiveSupport::TestCase
  setup do
    @host = create_user("host")
    @guest = create_user("guest")
    @game = Game.create_room!(user: @host, deck: create_battle_deck(@host))
    @game.join!(guest: @guest, deck: create_battle_deck(@guest))
    @game.reload
    # 2ターン目のホスト（"player"）の手番に固定し、手札・場を空にする
    @game.state.merge!("turn" => "player", "turn_count" => 2,
                       "player_hand" => [], "cpu_hand" => [], "player_field" => [], "cpu_field" => [])
    @game.save!
  end

  def give(side, card)
    @game.state["#{side}_hand"] << card.id
    card
  end

  def put_on_field(side, card)
    @game.state["#{side}_field"] << { "card_id" => card.id, "current_hp" => card.tier, "attacked" => false, "atk_bonus" => 0 }
  end

  def set(values)
    @game.state.merge!(values)
    @game.save!
  end

  test "マナは両者 1 から始まる" do
    assert_equal 1, @game.mana_of("player")
    assert_equal 1, @game.mana_of("cpu")
  end

  test "マナが足りないと魔法は使えず、コストがあっても関係ない" do
    spell = give("player", create_spell(@host, "炎", target: "enemy_player", action: "damage", value: 100)) # 2マナ
    set("player_mana" => 1, "player_cost" => 10)

    @game.select_spell("player", spell.id)

    assert_includes @game.state["player_hand"], spell.id
    assert_equal 2000, @game.hp_of("cpu")
    assert_match "マナが足りません（必要 2 / 現在 1）", @game.state["log"].last["t"]
  end

  test "魔法はマナを払い、コストは減らない" do
    spell = give("player", create_spell(@host, "炎", target: "enemy_player", action: "damage", value: 100))
    set("player_mana" => 3, "player_cost" => 4)

    @game.select_spell("player", spell.id)

    assert_equal 1, @game.mana_of("player")
    assert_equal 4, @game.cost_of("player")
    assert_equal 1900, @game.hp_of("cpu")
  end

  test "モンスターの召喚はコストを払い、マナは減らない" do
    monster = give("player", create_monster(@host, "竜", tier: 150)) # コスト2
    set("player_mana" => 3, "player_cost" => 4)

    @game.play_card("player", monster.id)

    assert_equal 2, @game.cost_of("player")
    assert_equal 3, @game.mana_of("player")
  end

  test "攻撃でモンスターを倒すと、倒した側のマナが +1" do
    put_on_field("player", create_monster(@host, "竜", tier: 300, attack: 300))
    put_on_field("cpu", create_monster(@guest, "小鬼", tier: 100, attack: 50))
    set("player_mana" => 2, "cpu_mana" => 2)

    @game.attack("player", 0, 0)

    assert_empty @game.state["cpu_field"]
    assert_equal 3, @game.mana_of("player")
    assert_equal 2, @game.mana_of("cpu")
  end

  test "魔法で倒しても +1、全体魔法で 2 体倒せば +2。倒されたコストの返却は今までどおり" do
    spell = give("player", create_spell(@host, "嵐", target: "enemy_all_monster", action: "damage", value: 300)) # 2 + 5 = 7マナ
    put_on_field("cpu", create_monster(@guest, "小鬼A", tier: 150))
    put_on_field("cpu", create_monster(@guest, "小鬼B", tier: 150))
    set("player_mana" => 7, "cpu_cost" => 0)

    @game.select_spell("player", spell.id)

    assert_empty @game.state["cpu_field"]
    assert_equal 2, @game.mana_of("player") # 7 - 7 + 2
    assert_equal 2, @game.cost_of("cpu")    # 2体 × (コスト2 × 0.5)
  end

  test "単体の破壊魔法で倒しても +1" do
    spell = give("player", create_spell(@host, "滅", target: "enemy_monster", action: "destroy", value: nil)) # 4マナ
    put_on_field("cpu", create_monster(@guest, "小鬼", tier: 100))
    set("player_mana" => 4)

    @game.select_spell("player", spell.id)
    @game.confirm_spell_target("player", 0)

    assert_empty @game.state["cpu_field"]
    assert_equal 1, @game.mana_of("player")
  end

  test "ターンが来るとマナ +1、上限は 10" do
    set("cpu_mana" => 4)
    @game.end_turn("player")
    assert_equal 5, @game.mana_of("cpu")

    set("turn" => "player", "player_mana" => 10)
    @game.end_turn("player")
    set("turn" => "cpu")
    @game.end_turn("cpu")
    assert_equal 10, @game.mana_of("player")
  end

  test "倒した分のマナも上限 10 を超えない" do
    put_on_field("player", create_monster(@host, "竜", tier: 300, attack: 300))
    put_on_field("cpu", create_monster(@guest, "小鬼", tier: 100))
    set("player_mana" => 10)

    @game.attack("player", 0, 0)

    assert_equal 10, @game.mana_of("player")
  end

  test "マナのない古い対戦は開始時の 1 として扱う" do
    @game.state.delete("player_mana")
    assert_equal 1, @game.mana_of("player")
  end
end
