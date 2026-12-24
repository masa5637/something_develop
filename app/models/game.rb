class Game < ApplicationRecord
  belongs_to :user                                        # ホスト（部屋を作った人 / CPU戦のプレイヤー）
  belongs_to :guest, class_name: "User", optional: true   # オンライン対戦で参加した人

  PLAYER_START_HP = 2000
  CPU_START_HP = 2000
  HAND_SIZE = 5
  FIELD_LIMIT = 5

  # ---- コスト設定 ----
  START_COST = 3          # 開始時のコスト
  COST_REFUND_RATE = 0.5  # 破壊されたモンスターのコストの何割を持ち主に返すか（1.0で全額）

  # ---- マナ設定（魔法カードはコストではなくマナで発動する） ----
  START_MANA = 1          # 開始時のマナ
  MAX_MANA = 10           # マナの上限
  MANA_PER_KILL = 1       # モンスターを1体倒すごとに倒した側が得るマナ

  # "player" = ホスト側 / "cpu" = CPU（CPU戦）またはゲスト（オンライン対戦）
  SIDES = %w[player cpu].freeze

  SINGLE_TARGET_EFFECTS = %w[enemy_monster self_monster].freeze

  # CPU戦の難易度（キー → 表示名）
  DIFFICULTIES = { "easy" => "弱", "mid" => "中", "hard" => "強" }.freeze

  # この人がホストまたはゲストの対戦（ホーム画面の記録・最近の対戦で使う）
  scope :involving, ->(user) { where(user_id: user.id).or(where(guest_id: user.id)) }

  ROOM_CODE_CHARS = %w[
    A B C D E F G H J K L M N P Q R S T U V W X Y Z 2 3 4 5 6 7 8 9
  ].freeze

  # =====================================================
  # 対戦の作成
  # =====================================================

  # CPU戦を開始する
  def self.start_for(user:, deck:, difficulty:)
    cpu_user = User.find_by!(email: "cpu_bot@arcana.local")
    prefix = "CPU_#{difficulty.upcase}_"
    cpu_deck = cpu_user.decks.where("name LIKE ?", "#{Deck.sanitize_sql_like(prefix)}%").to_a.sample
    if cpu_deck.nil?
      raise ActiveRecord::RecordNotFound, "CPUデッキが見つかりません（#{difficulty}）。rails db:seed を実行してください"
    end

    first_turn = SIDES.sample
    state = initial_state(deck, cpu_deck, first_turn)
    state["cpu_phase"] = "start" if first_turn == "cpu"

    create!(user: user, mode: "cpu", difficulty: difficulty, status: "in_progress", state: state)
  end

  # オンライン対戦の部屋を作る（相手が来るまで "waiting"）
  def self.create_room!(user:, deck:)
    create!(
      user: user,
      mode: "online",
      status: "waiting",
      room_code: generate_room_code,
      state: { "host_deck_id" => deck.id, "log" => [] }
    )
  end

  def self.generate_room_code
    loop do
      code = Array.new(4) { ROOM_CODE_CHARS.sample }.join
      return code unless where(status: "waiting", room_code: code).exists?
    end
  end

  def self.initial_state(player_deck, cpu_deck, first_turn)
    player_ids = player_deck.cards.pluck(:id).shuffle
    cpu_ids = cpu_deck.cards.pluck(:id).shuffle
    player_hand = player_ids.shift(HAND_SIZE)
    cpu_hand = cpu_ids.shift(HAND_SIZE)

    {
      "turn_count" => 1,
      "player_hp" => PLAYER_START_HP,
      "cpu_hp" => CPU_START_HP,
      "player_cost" => START_COST,
      "cpu_cost" => START_COST,
      "player_mana" => START_MANA,
      "cpu_mana" => START_MANA,
      "player_deck" => player_ids,
      "cpu_deck" => cpu_ids,
      "player_hand" => player_hand,
      "cpu_hand" => cpu_hand,
      "player_field" => [],
      "cpu_field" => [],
      "pending_spell_id" => nil,
      "pending_attacker_index" => nil,
      "cpu_phase" => nil,
      "last_event" => nil,
      "winner" => nil,
      "turn" => first_turn,
      "log" => [{ "t" => "{a}が先攻です！", "s" => first_turn, "h" => nil, "o" => nil }]
    }
  end

  # ルームコードで部屋に参加する（Web と API で共用）。
  # 戻り値の error は nil（成功）か :deck_required / :deck_invalid / :room_not_found / :own_room。
  JoinResult = Struct.new(:game, :error, keyword_init: true)

  def self.join_by_code(code:, guest:, deck:)
    return JoinResult.new(error: :deck_required) if deck.nil?
    return JoinResult.new(error: :deck_invalid) unless deck.valid_for_battle?

    code = code.to_s.strip.upcase
    game = nil
    transaction do
      game = lock.find_by(room_code: code, status: "waiting")
      game.join!(guest: guest, deck: deck) if game && game.user_id != guest.id
    end

    if game.nil?
      JoinResult.new(error: :room_not_found)
    elsif game.user_id == guest.id
      JoinResult.new(game: game, error: :own_room)
    else
      JoinResult.new(game: game)
    end
  end

  # =====================================================
  # ランダムマッチ（知らない人と対戦）
  # =====================================================
  #
  # ルームコードのない待機中の部屋（state["matchmaking"] = true）を使う。テーブルは増やさない。
  #  - ほかの人の待機中のランダムマッチがあれば、いちばん古いものに参加する
  #  - なければ自分の待機中の部屋を作り、相手が来るのを待つ（ホストの画面は今までどおり poll で切り替わる）
  #  - 待っている人の画面（またはアプリ）が poll するたびに host_seen_at を更新する。
  #    MATCHMAKING_ALIVE より前から poll していない部屋（画面を閉じた人）とはマッチしない
  #  - 2人が同時に押しても両方が部屋を作って待ち続けないよう、PostgreSQL の advisory lock で1人ずつ処理する

  MATCHMAKING_ALIVE = 20.seconds
  MATCHMAKING_LOCK_KEY = 4_242_001

  # 戻り値の error は nil（成功）か :deck_required / :deck_invalid（エラー文言は部屋の参加と同じ）
  MatchResult = Struct.new(:game, :matched, :error, keyword_init: true)

  scope :waiting_matchmaking, -> { where(mode: "online", status: "waiting").where("state->>'matchmaking' = 'true'") }

  def self.random_match!(user:, deck:)
    return MatchResult.new(error: :deck_required) if deck.nil?
    return MatchResult.new(error: :deck_invalid) unless deck.valid_for_battle?

    transaction do
      connection.execute("SELECT pg_advisory_xact_lock(#{MATCHMAKING_LOCK_KEY})")
      find_or_start_match(user, deck)
    end
  end

  def self.find_or_start_match(user, deck)
    now = Time.current.utc.iso8601

    # すでに自分が待っているなら、新しく作らずにその部屋に戻る（デッキは今回選んだものにする）
    own = waiting_matchmaking.where(user_id: user.id).order(:created_at).first
    if own
      own.update!(state: own.state.merge("host_deck_id" => deck.id, "host_seen_at" => now))
      return MatchResult.new(game: own, matched: false)
    end

    opponent = waiting_matchmaking.where.not(user_id: user.id)
                                  .where("(state->>'host_seen_at')::timestamptz > ?", MATCHMAKING_ALIVE.ago)
                                  .order(:created_at)
                                  .lock
                                  .first
    if opponent
      opponent.join!(guest: user, deck: deck)
      return MatchResult.new(game: opponent, matched: true)
    end

    game = create!(
      user: user, mode: "online", status: "waiting", room_code: nil,
      state: { "host_deck_id" => deck.id, "log" => [], "matchmaking" => true, "host_seen_at" => now }
    )
    MatchResult.new(game: game, matched: false)
  end
  private_class_method :find_or_start_match

  # 進行中の対戦の手札・山札・場にこのカードがあるか（あるカードを消すと、その対戦で Card.find が失敗する）
  def self.in_progress_using_card?(card_id)
    where(status: "in_progress").find_each.any? { |g| g.uses_card?(card_id) }
  end

  def uses_card?(card_id)
    SIDES.any? do |side|
      state["#{side}_hand"].to_a.include?(card_id) ||
        state["#{side}_deck"].to_a.include?(card_id) ||
        state["#{side}_field"].to_a.any? { |f| f["card_id"] == card_id }
    end || state["pending_spell_id"] == card_id
  end

  def matchmaking?
    waiting? && state["matchmaking"] == true
  end

  # 待っている人が画面を開いている印。updated_at は変えない（poll の version が変わって画面が再読み込みされないように）
  def mark_host_seen!
    return unless matchmaking?

    update_columns(state: state.merge("host_seen_at" => Time.current.utc.iso8601))
  end

  # ゲストが参加して対戦開始
  def join!(guest:, deck:)
    host_deck = Deck.find(state["host_deck_id"])
    self.guest = guest
    self.status = "in_progress"
    self.room_code = nil
    self.state = self.class.initial_state(host_deck, deck, SIDES.sample)
    save!
  end

  # =====================================================
  # モード・状態
  # =====================================================

  def cpu_mode?
    mode == "cpu"
  end

  def online?
    mode == "online"
  end

  def waiting?
    status == "waiting"
  end

  def in_progress?
    status == "in_progress"
  end

  def finished?
    status == "finished"
  end

  # この人が「どちら側」か（参加者でなければ nil）
  def side_for(user_record)
    return "player" if user_id == user_record.id
    return "cpu" if guest_id.present? && guest_id == user_record.id
    nil
  end

  def foe_of(side)
    side == "player" ? "cpu" : "player"
  end

  # 今その側が操作できるか
  def acting?(side)
    in_progress? && turn == side
  end

  def turn
    state["turn"]
  end

  def last_event
    state["last_event"]
  end

  def winner
    state["winner"] || (state["cpu_hp"].to_i <= 0 ? "player" : "cpu")
  end

  def display_name(side)
    if side == "player"
      user.username.presence || "プレイヤー"
    elsif online?
      guest&.username.presence || "プレイヤー"
    else
      "CPU"
    end
  end

  def avatar_label(side)
    side == "cpu" && cpu_mode? ? "CPU" : display_name(side).first(2)
  end

  # =====================================================
  # 読み取り用メソッド（side は "player" か "cpu"）
  # =====================================================

  def hp_of(side)
    state["#{side}_hp"].to_i
  end

  def cost_of(side)
    state["#{side}_cost"].to_i
  end

  def deck_count(side)
    state["#{side}_deck"].to_a.size
  end

  def hand_count(side)
    state["#{side}_hand"].to_a.size
  end

  def hand_cards(side)
    Card.where(id: state["#{side}_hand"])
  end

  # マナのキーがない古い対戦は開始時の値として扱う
  def mana_of(side)
    state.fetch("#{side}_mana", START_MANA).to_i
  end

  # モンスターはコスト、魔法はマナで払う
  def can_afford?(side, card)
    card.spell? ? card.cost <= mana_of(side) : card.cost <= cost_of(side)
  end

  def field_monsters(side)
    state["#{side}_field"].map.with_index do |f, i|
      card = Card.find(f["card_id"])
      { index: i, card: card, current_hp: f["current_hp"], attacked: f["attacked"],
        atk: card.attack + f["atk_bonus"].to_i, stunned: f["stunned"].to_i }
    end
  end

  # ログを「見ている人」の視点で文章にして返す
  #  {a} → 自分なら「あなた」、相手なら「相手」
  def log_lines(viewer_side, limit = nil)
    lines = Array(state["log"]).filter_map do |entry|
      next entry if entry.is_a?(String)
      next if entry["o"] && entry["o"] != viewer_side

      side = entry["s"]
      text = (side && side != viewer_side && entry["h"]) ? entry["h"] : entry["t"]
      text.gsub("{a}", side == viewer_side ? "あなた" : "相手")
    end
    limit ? lines.last(limit) : lines
  end

  # text: 表示する文章 / side: 行動した側 / hide: 相手には見せない部分を伏せた文章 / only: その側にだけ見せる
  def add_log(text, side = nil, hide: nil, only: nil)
    state["log"] ||= []
    state["log"] << { "t" => text, "s" => side, "h" => hide, "o" => only }
    state["log"].shift while state["log"].size > 30
  end

  # =====================================================
  # プレイヤーの行動
  # =====================================================

  def play_card(side, card_id)
    return unless acting?(side)
    return unless state["#{side}_hand"].include?(card_id)

    card = Card.find(card_id)

    if card.monster?
      if state["#{side}_field"].size >= FIELD_LIMIT
        add_log("モンスターゾーンがいっぱいです", nil, only: side)
        save!
        return
      end
      unless can_afford?(side, card)
        add_log("コストが足りません（必要 #{card.cost} / 現在 #{cost_of(side)}）", nil, only: side)
        save!
        return
      end

      state["#{side}_cost"] = cost_of(side) - card.cost
      state["#{side}_field"] << new_field_entry(card)
      state["#{side}_hand"].delete(card_id)
      state["last_event"] = { "type" => "summon", "side" => side, "index" => state["#{side}_field"].size - 1 }
      add_log("{a}が#{card.name}を召喚した！（コスト#{card.cost}）", side)
      save!
    else
      select_spell(side, card_id)
    end
  end

  def select_attacker(side, attacker_index)
    return unless acting?(side)
    return if state["turn_count"] == 1

    attacker = state["#{side}_field"][attacker_index]
    return if attacker.nil? || attacker["attacked"] || stunned?(attacker)

    if state["#{foe_of(side)}_field"].empty?
      attack(side, attacker_index)
    else
      state["pending_attacker_index"] = attacker_index
      save!
    end
  end

  def pending_attacker(side = turn)
    return nil if state["pending_attacker_index"].nil?
    state["#{side}_field"][state["pending_attacker_index"]]
  end

  def confirm_attack_target(side, target_index)
    return unless acting?(side)
    return if state["pending_attacker_index"].nil?

    attacker_index = state["pending_attacker_index"]
    state["pending_attacker_index"] = nil
    attack(side, attacker_index, target_index)
    save!
  end

  def cancel_attack(side)
    return unless acting?(side)
    state["pending_attacker_index"] = nil
    save!
  end

  def attack(side, attacker_index, target_index = nil)
    return unless acting?(side)
    return if state["turn_count"] == 1

    foe = foe_of(side)
    attacker = state["#{side}_field"][attacker_index]
    return if attacker.nil? || attacker["attacked"] || stunned?(attacker)

    attacker_card = Card.find(attacker["card_id"])
    power = [attacker_card.attack + attacker["atk_bonus"].to_i, 0].max

    if state["#{foe}_field"].empty?
      state["#{foe}_hp"] -= power
      add_log("{a}の#{attacker_card.name}が直接攻撃！ #{power}ダメージ！", side)
      state["last_event"] = { "type" => "direct", "side" => side, "index" => attacker_index }
    else
      return if target_index.nil?
      target = state["#{foe}_field"][target_index]
      return if target.nil?

      target_card = Card.find(target["card_id"])
      damage = [power - target_card.defense, 0].max
      target["current_hp"] -= damage
      add_log("{a}の#{attacker_card.name}が#{target_card.name}を攻撃！ #{damage}ダメージ！", side)

      survived_index = target_index
      if target["current_hp"] <= 0
        add_log("#{target_card.name}は破壊された！")
        state["#{foe}_field"].delete_at(target_index)
        refund_cost(foe, target_card)
        gain_mana_for_kill(side)
        survived_index = nil
      end

      state["last_event"] = { "type" => "attack", "side" => side, "index" => attacker_index, "target" => survived_index }
    end

    attacker["attacked"] = true
    save!
    check_finish!
  end

  def end_turn(side)
    return unless acting?(side)

    next_side = foe_of(side)

    state["pending_spell_id"] = nil
    state["pending_attacker_index"] = nil
    state["last_event"] = nil
    state["#{side}_field"].each { |f| f["attacked"] = false }
    wear_off_stun(side)
    state["turn_count"] += 1
    state["turn"] = next_side

    if cpu_mode? && next_side == "cpu"
      # CPUのターンは cpu_step が1手ずつ進める
      state["cpu_phase"] = "start"
    else
      begin_turn(next_side)
    end

    save!
  end

  def surrender(side)
    return unless in_progress?

    state["#{side}_hp"] = 0
    add_log("{a}は降参した", side)
    save!
    check_finish!
  end

  # =====================================================
  # 魔法カード
  # =====================================================

  def select_spell(side, card_id)
    return unless acting?(side)
    return unless state["#{side}_hand"].include?(card_id)

    card = Card.find(card_id)
    return unless card.spell?

    unless can_afford?(side, card)
      add_log("マナが足りません（必要 #{card.cost} / 現在 #{mana_of(side)}）", nil, only: side)
      save!
      return
    end

    if SINGLE_TARGET_EFFECTS.include?(card.effect_target)
      field = card.effect_target == "enemy_monster" ? "#{foe_of(side)}_field" : "#{side}_field"
      if state[field].empty?
        add_log("対象にできるモンスターがいません", nil, only: side)
        save!
        return
      end
      state["pending_spell_id"] = card_id
      save!
    else
      cast_spell(side, card)
    end
  end

  def pending_spell
    return nil unless state["pending_spell_id"]
    Card.find(state["pending_spell_id"])
  end

  def confirm_spell_target(side, target_index)
    return unless acting?(side)
    return unless state["pending_spell_id"]

    card = Card.find(state["pending_spell_id"])
    return unless state["#{side}_hand"].include?(card.id)
    return unless can_afford?(side, card)

    cast_spell(side, card, target_index)
  end

  def cancel_spell(side)
    return unless acting?(side)
    state["pending_spell_id"] = nil
    save!
  end

  # =====================================================
  # CPUの行動（1手ずつ進める）
  # 画面が数秒ごとに呼び出す。1回の呼び出しで1アクションだけ実行する。
  #   start → summon（1体ずつ）→ attack（1体ずつ）→ end
  # =====================================================

  def cpu_step
    return unless cpu_mode? && in_progress? && turn == "cpu"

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

  def new_field_entry(card)
    { "card_id" => card.id, "current_hp" => card.tier, "attacked" => false, "atk_bonus" => 0, "stunned" => 0 }
  end

  # 行動不能（残りターン数が 1 以上）のモンスターは攻撃できない
  def stunned?(entry)
    entry["stunned"].to_i.positive?
  end

  # 持ち主のターンが終わるたびに、行動不能の残りターンを 1 減らす
  def wear_off_stun(side)
    state["#{side}_field"].each do |f|
      next unless stunned?(f)

      f["stunned"] = f["stunned"].to_i - 1
      add_log("#{Card.find(f["card_id"]).name}は動けるようになった") unless stunned?(f)
    end
  end

  # ターン開始時の処理（コスト+1、ドロー）。ゲーム最初のターンは行わない。
  def begin_turn(side)
    add_log("{a}のターンです", side)
    return if state["turn_count"] == 1

    gain_cost(side)
    gain_mana(side)
    draw_card(side)
  end

  # ---- CPUの各フェーズ ----

  def cpu_phase_start
    state["last_event"] = nil
    begin_turn("cpu")
    state["cpu_phase"] = "summon"
  end

  def cpu_phase_summon
    card = cpu_summon_candidate

    if card
      state["cpu_cost"] = cost_of("cpu") - card.cost
      state["cpu_field"] << new_field_entry(card)
      state["cpu_hand"].delete(card.id)
      add_log("{a}が#{card.name}を召喚した！（コスト#{card.cost}）", "cpu")
      state["last_event"] = { "type" => "summon", "side" => "cpu", "index" => state["cpu_field"].size - 1 }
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

    index = state["cpu_field"].index { |f| !f["attacked"] && !stunned?(f) }
    if index.nil?
      state["cpu_phase"] = "end"
      return cpu_phase_end
    end

    attacker = state["cpu_field"][index]
    attacker_card = Card.find(attacker["card_id"])
    power = [attacker_card.attack + attacker["atk_bonus"].to_i, 0].max

    if state["player_field"].empty?
      state["player_hp"] -= power
      add_log("{a}の#{attacker_card.name}が直接攻撃！ #{power}ダメージ！", "cpu")
      state["last_event"] = { "type" => "direct", "side" => "cpu", "index" => index }
    else
      target = state["player_field"].first
      target_card = Card.find(target["card_id"])
      damage = [power - target_card.defense, 0].max
      target["current_hp"] -= damage
      add_log("{a}の#{attacker_card.name}が#{target_card.name}を攻撃！ #{damage}ダメージ！", "cpu")

      target_index = 0
      if target["current_hp"] <= 0
        add_log("#{target_card.name}は破壊された！")
        state["player_field"].shift
        refund_cost("player", target_card)
        gain_mana_for_kill("cpu")
        target_index = nil
      end
      state["last_event"] = { "type" => "attack", "side" => "cpu", "index" => index, "target" => target_index }
    end

    attacker["attacked"] = true
  end

  def cpu_phase_end
    state["cpu_field"].each { |f| f["attacked"] = false }
    state["player_field"].each { |f| f["attacked"] = false }
    wear_off_stun("cpu")
    state["turn_count"] += 1
    state["turn"] = "player"
    state["cpu_phase"] = nil
    state["last_event"] = nil
    begin_turn("player")
  end

  # CPUが次に召喚するモンスター（払えるものの中でコスト最大）
  def cpu_summon_candidate
    return nil if state["cpu_field"].size >= FIELD_LIMIT

    state["cpu_hand"].map { |id| Card.find(id) }
                     .select { |c| c.monster? && c.cost <= cost_of("cpu") }
                     .max_by(&:cost)
  end

  # ---- コスト処理 ----

  def gain_cost(side)
    key = "#{side}_cost"
    state[key] = [state[key].to_i + 1, Card::MAX_COST].min
  end

  # ---- マナ処理 ----

  def gain_mana(side, amount = 1)
    state["#{side}_mana"] = [mana_of(side) + amount, MAX_MANA].min
  end

  # モンスターを倒した側のマナを増やす（攻撃でも魔法でも）
  def gain_mana_for_kill(side)
    before = mana_of(side)
    gain_mana(side, MANA_PER_KILL)
    gained = mana_of(side) - before
    add_log("{a}のマナが#{gained}増えた", side) if gained.positive?
  end

  # 破壊されたモンスターのコストを持ち主に返す
  def refund_cost(side, card)
    amount = (card.cost * COST_REFUND_RATE).floor
    return if amount <= 0

    key = "#{side}_cost"
    state[key] = [state[key].to_i + amount, Card::MAX_COST].min
    add_log("{a}のコストが#{amount}回復した", side)
  end

  # ---- 魔法の効果 ----

  def cast_spell(side, card, target_index = nil)
    state["#{side}_mana"] = mana_of(side) - card.cost
    state["last_event"] = nil
    add_log("{a}が#{card.name}を発動した！（マナ#{card.cost}）", side)
    apply_spell(card, attacker: side, target_index: target_index)

    state["#{side}_hand"].delete(card.id)
    state["pending_spell_id"] = nil
    save!
    check_finish!
  end

  def apply_spell(card, attacker:, target_index: nil)
    own = attacker
    foe = foe_of(attacker)
    value = card.effect_value.to_i

    case card.effect_target
    when "enemy_monster"
      apply_to_monster(card, "#{foe}_field", target_index, value, caster: own)
    when "self_monster"
      apply_to_monster(card, "#{own}_field", target_index, value, caster: own)
    when "enemy_all_monster"
      (state["#{foe}_field"].size - 1).downto(0) do |i|
        apply_to_monster(card, "#{foe}_field", i, value, caster: own)
      end
    when "enemy_player"
      apply_to_player(card, foe, value, caster: own)
    when "self_player"
      apply_to_player(card, own, value, caster: own)
    end
  end

  def apply_to_monster(card, field, index, value, caster:)
    return if index.nil?
    target = state[field][index]
    return if target.nil?

    target_card = Card.find(target["card_id"])
    owner = field.delete_suffix("_field")

    case card.effect_action
    when "destroy"
      destroy_by_spell(field, index, target_card, owner, caster)
    when "damage"
      target["current_hp"] -= value
      add_log("#{target_card.name}に#{value}ダメージ！")
      destroy_by_spell(field, index, target_card, owner, caster) if target["current_hp"] <= 0
    when "drain"
      dealt = [value, target["current_hp"]].min
      target["current_hp"] -= value
      add_log("#{target_card.name}に#{value}ダメージ！")
      heal_player(caster, dealt)
      destroy_by_spell(field, index, target_card, owner, caster) if target["current_hp"] <= 0
    when "reattack"
      target["attacked"] = false
      add_log("#{target_card.name}はもう一度攻撃できるようになった！")
    when "stun"
      target["stunned"] = [target["stunned"].to_i, value].max
      add_log("#{target_card.name}は#{value}ターン行動不能になった！")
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

  def apply_to_player(card, target_side, value, caster:)
    hp_key = "#{target_side}_hp"

    case card.effect_action
    when "damage"
      state[hp_key] -= value
      add_log("{a}に#{value}ダメージ！", target_side)
    when "heal"
      heal_player(target_side, value)
    when "drain"
      state[hp_key] -= value
      add_log("{a}に#{value}ダメージ！", target_side)
      heal_player(caster, value)
    when "draw"
      drawn = value.times.count { draw_card(target_side) }
      if drawn < value
        add_log("山札がないため、{a}は#{drawn}枚だけ引いた", target_side)
      end
    end
  end

  def heal_player(side, amount)
    return if amount <= 0

    state["#{side}_hp"] = [state["#{side}_hp"] + amount, PLAYER_START_HP].min
    add_log("{a}のHPが#{amount}回復！", side)
  end

  # 魔法でモンスターを倒したとき（コストの返却、倒した側のマナ +1）
  def destroy_by_spell(field, index, target_card, owner, caster)
    state[field].delete_at(index)
    add_log("#{target_card.name}は破壊された！")
    refund_cost(owner, target_card)
    gain_mana_for_kill(caster) unless owner == caster
  end

  # ---- 勝敗・ドロー ----

  def check_finish!
    return if finished?

    loser = SIDES.find { |s| state["#{s}_hp"].to_i <= 0 }
    return if loser.nil?

    self.status = "finished"
    state["winner"] = foe_of(loser)
    add_log("{a}の勝利！", state["winner"])
    save!
  end

  # 山札から1枚引く。引けたら true
  def draw_card(side)
    deck_key = "#{side}_deck"
    return false if state[deck_key].empty?

    drawn_id = state[deck_key].shift
    state["#{side}_hand"] << drawn_id
    card = Card.find(drawn_id)
    add_log("{a}は#{card.name}をドローした", side, hide: "{a}はカードをドローした")
    true
  end
end
