# API テスト用の共通ヘルパー
module ApiHelper
  def auth_headers(user, token: nil)
    token ||= ApiToken.issue!(user: user, name: "test").last
    { "Authorization" => "Bearer #{token}" }
  end

  def json
    JSON.parse(response.body)
  end

  def assert_error(status, code)
    assert_response status
    assert_equal code, json.dig("error", "code"), response.body
  end

  def create_user(name)
    User.create!(email: "#{name}@example.com", password: "password", username: name)
  end

  def create_monster(user, name, tier: 100, attack: nil)
    attack ||= tier / 2
    user.cards.create!(name: name, card_type: "monster", tier: tier, attack: attack, defense: tier - attack)
  end

  def create_spell(user, name, target: "enemy_player", action: "damage", value: 100)
    user.cards.create!(name: name, card_type: "spell", effect_target: target, effect_action: action, effect_value: value)
  end

  # 対戦ルールを満たすデッキ（モンスター5枚・魔法5枚、すべてコスト1〜2）
  def create_battle_deck(user, deck_name: "デッキ", prefix: user.username)
    deck = user.decks.create!(name: deck_name)
    5.times { |i| deck.cards << create_monster(user, "#{prefix}のモンスター#{i}") }
    5.times { |i| deck.cards << create_spell(user, "#{prefix}の魔法#{i}") }
    deck
  end

  # seeds に依存しない CPU ユーザーと CPU デッキ
  def create_cpu_setup(difficulty: "easy")
    cpu = User.find_by(email: User::CPU_EMAIL) ||
          User.create!(email: User::CPU_EMAIL, password: SecureRandom.hex(16), username: "CPU")
    create_battle_deck(cpu, deck_name: "CPU_#{difficulty.upcase}_テスト", prefix: "CPU")
    cpu
  end

  # 手番を固定する（先攻はランダムなので、テストでは決め打ちにする）
  def force_turn(game, side)
    game.state["turn"] = side
    game.state["cpu_phase"] = side == "cpu" && game.cpu_mode? ? "start" : nil
    game.save!
    game
  end

  # レスポンスに含まれるカード ID をすべて集める
  def card_ids_in(obj, acc = [])
    case obj
    when Hash
      acc << obj["card"]["id"] if obj["card"].is_a?(Hash)
      acc << obj["id"] if obj.key?("card_type")
      obj.each_value { |v| card_ids_in(v, acc) }
    when Array
      obj.each { |v| card_ids_in(v, acc) }
    end
    acc
  end

  def all_keys_in(obj, acc = [])
    case obj
    when Hash
      obj.each { |k, v| acc << k; all_keys_in(v, acc) }
    when Array
      obj.each { |v| all_keys_in(v, acc) }
    end
    acc
  end
end

class ActionDispatch::IntegrationTest
  include ApiHelper
end

class ActiveSupport::TestCase
  include ApiHelper
end
