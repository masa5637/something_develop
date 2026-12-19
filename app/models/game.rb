class Game < ApplicationRecord
  belongs_to :user

  PLAYER_START_HP = 2000
  CPU_START_HP = 2000
  HAND_SIZE = 5
  FIELD_LIMIT = 5

  # ---- コスト設定 ----
  START_COST = 3          # 開始時のコスト
  COST_REFUND_RATE = 0.5  # 破壊されたモンスターのコストの何割を持ち主に返すか（1.0で全額）

  SINGLE_TARGET_EFFECTS = %w[enemy_monster self_monster].freeze

  # ---- 対戦開始 ----

  def self.start_for(user:, deck:, difficulty:)
    player_deck_card_ids = deck.cards.pluck(:id).shuffle
    player_hand_ids = player_deck_card_ids.shift(HAND_SIZE)

    cpu_user = User.find_by!(email: "cpu_bot@arcana.local")
    prefix = "CPU_#{difficulty.upcase}_"
    cpu_deck = cpu_user.decks.where("name LIKE ?", "#{Deck.sanitize_sql_like(prefix)}%").to_a.sample
    if cpu_deck.nil?
      raise ActiveRecord::RecordNotFound, "CPUデッキが見つかりません（#{difficulty}）。rails db:seed を実行してください"
    end
    cpu_deck_ids = cpu_deck.cards.pluck(:id).shuffle
    cpu_hand_ids = cpu_deck_ids.shift(HAND_SIZE)

    first_turn = ["player", "cpu"].sample

    create!(
      user: user,
      difficulty: difficulty,
      status: "in_progress",
      state: {
        "turn_count" => 1,
        "player_hp" => PLAYER_START_HP,
        "cpu_hp" => CPU_START_HP,
        "player_cost" => START_COST,
        "cpu_cost" => START_COST,
        "player_deck" => player_deck_card_ids,
        "cpu_deck" => cpu_deck_ids,
        "player_hand" => player_hand_ids,
        "cpu_hand" => cpu_hand_ids,
        "player_field" => [],
        "cpu_field" => [],
        "pending_spell_id" => nil,
        "pending_attacker_index" => nil,
        "cpu_phase" => first_turn == "cpu" ? "start" : nil,
        "last_event" => nil,
        "turn" => first_turn,
        "log" => [first_turn == "player" ? "あなたが先攻です！" : "相手が先攻です！"]
      }
    )
    # CPU先攻の場合は、対戦画面が cpu_step を自動で呼んで1手ずつ進める
  end

  # ---- 読み取り用メソッド ----

  def player_hp
    state["player_hp"]
  end

  def cpu_hp
    state["cpu_hp"]
  end

  def player_cost
    state["player_cost"].to_i
  end

  def cpu_cost
    state["cpu_cost"].to_i
  end

  def can_afford?(card)
    card.cost <= player_cost
  end

  def turn
    state["turn"]
  end

  def log
    state["log"]
  end

  # 直前に起きたCPUの行動（画面の演出用）
  # { "type" => "summon" | "attack" | "direct", "index" => CPU側の位置, "target" => 自分側の位置 }
  def last_event
    state["last_event"]
  end

  def player_hand_cards
    Card.where(id: state["player_hand"])
  end

  def player_field_monsters
    state["player_field"].map.with_index do |f, i|
      card = Card.find(f["card_id"])
      { index: i, card: card, current_hp: f["current_hp"], attacked: f["attacked"],
        atk: card.attack + f["atk_bonus"].to_i }
    end
  end

  def cpu_field_monsters
    state["cpu_field"].map.with_index do |f, i|
      card = Card.find(f["card_id"])
      { index: i, card: card, current_hp: f["current_hp"], attacked: f["attacked"],
        atk: card.attack + f["atk_bonus"].to_i }
    end
  end

  def add_log(message)
    state["log"] << message
    state["log"].shift if state["log"].size > 20
  end

  def finished?
    status == "finished"
  end

  # ---- プレイヤーの行動 ----

  def play_card(card_id)
    return unless turn == "player"
    card = Card.find(card_id)
    return unless state["player_hand"].include?(card_id)

    if card.monster?
      if state["player_field"].size >= FIELD_LIMIT
        add_log("モンスターゾーンがいっぱいです")
        save!
        return
      end
      unless can_afford?(card)
        add_log("コストが足りません（必要 #{card.cost} / 現在 #{player_cost}）")
        save!
        return
      end

      state["player_cost"] = player_cost - card.cost
      state["player_field"] << { "card_id" => card.id, "current_hp" => card.tier, "attacked" => false, "atk_bonus" => 0 }
      add_log("#{card.name}を召喚した！（コスト#{card.cost}）")
      state["player_hand"].delete(card_id)
      save!
    else
      select_spell(card_id)
    end
  end

  def select_attacker(attacker_index)
    return unless turn == "player"
    return if state["turn_count"] == 1
    attacker = state["player_field"][attacker_index]
    return if attacker.nil? || attacker["attacked"]

    if state["cpu_field"].empty?
      attack(attacker_index)
    else
      state["pending_attacker_index"] = attacker_index
      save!
    end
  end

  def pending_attacker
    return nil if state["pending_attacker_index"].nil?
    state["player_field"][state["pending_attacker_index"]]
  end

  def confirm_attack_target(target_index)
    return if state["pending_attacker_index"].nil?
    attacker_index = state["pending_attacker_index"]
    state["pending_attacker_index"] = nil
    attack(attacker_index, target_index)
  end

  def cancel_attack
    state["pending_attacker_index"] = nil
    save!
  end

  def attack(attacker_index, target_index = nil)
    return unless turn == "player"
    return if state["turn_count"] == 1
    attacker = state["player_field"][attacker_index]
    return if attacker.nil? || attacker["attacked"]

    attacker_card = Card.find(attacker["card_id"])
    power = [attacker_card.attack + attacker["atk_bonus"].to_i, 0].max

    if state["cpu_field"].empty?
      state["cpu_hp"] -= power
      add_log("#{attacker_card.name}が直接攻撃！ #{power}ダメージ！")
    else
      target = state["cpu_field"][target_index]
      return if target.nil?
      target_card = Card.find(target["card_id"])

      damage = [power - target_card.defense, 0].max
      target["current_hp"] -= damage
      add_log("#{attacker_card.name}が#{target_card.name}を攻撃！ #{damage}ダメージ！")

      if target["current_hp"] <= 0
        add_log("#{target_card.name}は破壊された！")
        state["cpu_field"].delete_at(target_index)
        refund_cost("cpu", target_card)
      end
    end

    attacker["attacked"] = true
    save!
    check_finish!
  end

  # ターン終了：CPUのターンを「開始状態」にするだけ。
  # 実際の行動は cpu_step が1手ずつ進める。
  def end_turn
    return unless turn == "player"
    state["pending_spell_id"] = nil
    state["pending_attacker_index"] = nil
    state["turn"] = "cpu"
    state["turn_count"] += 1
    state["cpu_phase"] = "start"
    state["last_event"] = nil
    save!
  end

  # ---- 魔法カードの対象選択 ----

  def select_spell(card_id)
    return unless turn == "player"
    card = Card.find(card_id)
    return unless card.spell?
    return unless state["player_hand"].include?(card_id)

    unless can_afford?(card)
      add_log("コストが足りません（必要 #{card.cost} / 現在 #{player_cost}）")
      save!
      return
    end

    if SINGLE_TARGET_EFFECTS.include?(card.effect_target)
      field = card.effect_target == "enemy_monster" ? "cpu_field" : "player_field"
      if state[field].empty?
        add_log("対象にできるモンスターがいません")
        save!
        return
      end
      state["pending_spell_id"] = card_id
      save!
    else
      state["player_cost"] = player_cost - card.cost
      apply_spell(card, attacker: "player")
      add_log("#{card.name}を発動した！（コスト#{card.cost}）")
      state["player_hand"].delete(card_id)
      save!
      check_finish!
    end
  end

  def pending_spell
    return nil unless state["pending_spell_id"]
    Card.find(state["pending_spell_id"])
  end

  def confirm_spell_target(target_index)
    return unless state["pending_spell_id"]
    card_id = state["pending_spell_id"]
    card = Card.find(card_id)
    return unless can_afford?(card)

    state["player_cost"] = player_cost - card.cost
    apply_spell(card, attacker: "player", target_index: target_index)
    add_log("#{card.name}を発動した！（コスト#{card.cost}）")

    state["player_hand"].delete(card_id)
    state["pending_spell_id"] = nil
    save!
    check_finish!
  end

  def cancel_spell
    state["pending_spell_id"] = nil
    save!
  end

  # ---- CPUの行動（1手ずつ進める） ----
  # 画面が数秒ごとに呼び出す。1回の呼び出しで1アクションだけ実行する。
  #   start  → ターン開始（コスト回復・ドロー）
  #   summon → モンスターを1体召喚（出せなくなったら attack へ）
  #   attack → モンスター1体で攻撃（攻撃できる子がいなくなったら end へ）
  #   end    → プレイヤーのターンへ

  def cpu_step
    return unless turn == "cpu"
    return if finished?

    case state["cpu_phase"]
    when "start"  then cpu_phase_start
    when "summon" then cpu_phase_summon
    when "attack" then cpu_phase_attack
    else               cpu_phase_end
    end

    save!
    check_finish!
  end

  private

  # ---- CPUの各フェーズ ----

  def cpu_phase_start
    state["last_event"] = nil
    add_log("相手のターン！")
    unless state["turn_count"] == 1
      gain_cost("cpu")
      draw_card("cpu")
    end
    state["cpu_phase"] = "summon"
  end

  def cpu_phase_summon
    card = cpu_summon_candidate

    if card
      state["cpu_cost"] = cpu_cost - card.cost
      state["cpu_field"] << { "card_id" => card.id, "current_hp" => card.tier, "attacked" => false, "atk_bonus" => 0 }
      state["cpu_hand"].delete(card.id)
      add_log("相手が#{card.name}を召喚した！（コスト#{card.cost}）")
      state["last_event"] = { "type" => "summon", "index" => state["cpu_field"].size - 1 }
    else
      state["cpu_phase"] = "attack"
      cpu_phase_attack
    end
  end

  def cpu_phase_attack
    # 先攻1ターン目は攻撃できない
    if state["turn_count"] == 1
      state["cpu_phase"] = "end"
      return cpu_phase_end
    end

    index = state["cpu_field"].index { |f| !f["attacked"] }
    if index.nil?
      state["cpu_phase"] = "end"
      return cpu_phase_end
    end

    attacker = state["cpu_field"][index]
    attacker_card = Card.find(attacker["card_id"])
    power = [attacker_card.attack + attacker["atk_bonus"].to_i, 0].max

    if state["player_field"].empty?
      state["player_hp"] -= power
      add_log("相手の#{attacker_card.name}が直接攻撃！ #{power}ダメージ！")
      state["last_event"] = { "type" => "direct", "index" => index }
    else
      target = state["player_field"].first
      target_card = Card.find(target["card_id"])
      damage = [power - target_card.defense, 0].max
      target["current_hp"] -= damage
      add_log("相手の#{attacker_card.name}が#{target_card.name}を攻撃！ #{damage}ダメージ！")

      target_index = 0
      if target["current_hp"] <= 0
        add_log("#{target_card.name}は破壊された！")
        state["player_field"].shift
        refund_cost("player", target_card)
        target_index = nil
      end
      state["last_event"] = { "type" => "attack", "index" => index, "target" => target_index }
    end

    attacker["attacked"] = true
  end

  def cpu_phase_end
    state["player_field"].each { |f| f["attacked"] = false }
    state["cpu_field"].each { |f| f["attacked"] = false }
    state["turn_count"] += 1
    state["turn"] = "player"
    state["cpu_phase"] = nil
    state["last_event"] = nil
    gain_cost("player")
    draw_card("player")
    add_log("あなたのターンです")
  end

  # CPUが次に召喚するモンスター（払えるものの中でコスト最大）
  def cpu_summon_candidate
    return nil if state["cpu_field"].size >= FIELD_LIMIT

    state["cpu_hand"].map { |id| Card.find(id) }
                     .select { |c| c.monster? && c.cost <= cpu_cost }
                     .max_by(&:cost)
  end

  # ---- コスト処理 ----

  def gain_cost(owner)
    key = "#{owner}_cost"
    state[key] = [state[key].to_i + 1, Card::MAX_COST].min
  end

  # 破壊されたモンスターのコストを持ち主に返す
  def refund_cost(owner, card)
    amount = (card.cost * COST_REFUND_RATE).floor
    return if amount <= 0

    key = "#{owner}_cost"
    state[key] = [state[key].to_i + amount, Card::MAX_COST].min
    add_log("#{owner == 'player' ? 'あなた' : '相手'}のコストが#{amount}回復した")
  end

  # ---- 魔法の効果 ----

  def apply_spell(card, attacker:, target_index: nil)
    own = attacker == "player" ? "player" : "cpu"
    foe = attacker == "player" ? "cpu" : "player"
    value = card.effect_value.to_i

    case card.effect_target
    when "enemy_monster"
      apply_to_monster(card, "#{foe}_field", target_index, value)
    when "self_monster"
      apply_to_monster(card, "#{own}_field", target_index, value)
    when "enemy_all_monster"
      (state["#{foe}_field"].size - 1).downto(0) do |i|
        apply_to_monster(card, "#{foe}_field", i, value)
      end
    when "enemy_player"
      apply_to_player(card, "#{foe}_hp", value)
    when "self_player"
      apply_to_player(card, "#{own}_hp", value)
    end
  end

  def apply_to_monster(card, field, index, value)
    target = state[field][index]
    return if target.nil?
    target_card = Card.find(target["card_id"])
    owner = field.delete_suffix("_field")

    case card.effect_action
    when "destroy"
      state[field].delete_at(index)
      add_log("#{target_card.name}は破壊された！")
      refund_cost(owner, target_card)
    when "damage"
      target["current_hp"] -= value
      add_log("#{target_card.name}に#{value}ダメージ！")
      if target["current_hp"] <= 0
        state[field].delete_at(index)
        add_log("#{target_card.name}は破壊された！")
        refund_cost(owner, target_card)
      end
    when "heal"
      target["current_hp"] = [target["current_hp"] + value, target_card.tier].min
      add_log("#{target_card.name}のHPが#{value}回復！")
    when "atk_up"
      target["atk_bonus"] = target["atk_bonus"].to_i + value
      add_log("#{target_card.name}のATKが#{value}上がった！")
    when "atk_down"
      target["atk_bonus"] = target["atk_bonus"].to_i - value
      add_log("#{target_card.name}のATKが#{value}下がった！")
    end
  end

  def apply_to_player(card, hp_key, value)
    case card.effect_action
    when "damage"
      state[hp_key] -= value
      add_log("#{value}ダメージ！")
    when "heal"
      state[hp_key] = [state[hp_key] + value, PLAYER_START_HP].min
      add_log("HPが#{value}回復！")
    end
  end

  def check_finish!
    if state["cpu_hp"] <= 0
      self.status = "finished"
      add_log("勝利！")
      save!
    elsif state["player_hp"] <= 0
      self.status = "finished"
      add_log("敗北…")
      save!
    end
  end

  def draw_card(side)
    deck_key = "#{side}_deck"
    hand_key = "#{side}_hand"
    return if state[deck_key].empty?

    drawn_id = state[deck_key].shift
    state[hand_key] << drawn_id
    card = Card.find(drawn_id)
    add_log("#{side == 'player' ? 'あなた' : '相手'}は#{card.name}をドローした")
  end
end