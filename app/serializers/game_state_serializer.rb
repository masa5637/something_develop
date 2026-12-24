# 対戦状態を「見ている人」の視点で JSON にする。
#
# 不正防止のため、次のものは絶対に返さない:
#  - 相手の手札の中身、両者の山札の中身（枚数だけ返す）
#  - state カラムそのもの、state["log"] の生データ（log_lines で相手に伏せた文章を使う）
#  - 相手の手番中の保留中の魔法・攻撃（pending_*）
# 内部の "player" / "cpu" は外に出さず、me / opponent に変換する。
class GameStateSerializer
  def initialize(game, viewer_side, image_url_builder)
    @game = game
    @me = viewer_side
    @foe = game.foe_of(viewer_side)
    @image_url_builder = image_url_builder
  end

  def as_json(*)
    json = {
      id: @game.id,
      mode: @game.mode,
      difficulty: @game.difficulty,
      status: @game.status,
      version: @game.updated_at.utc.iso8601(6),
      room_code: room_code,
      matchmaking: @game.matchmaking?
    }
    return json.merge(waiting_fields) if @game.waiting?

    json.merge(
      turn_count: state["turn_count"],
      is_my_turn: my_turn?,
      can_attack_this_turn: state["turn_count"] != 1,
      cpu_turn: @game.cpu_mode? && @game.in_progress? && @game.turn == "cpu",
      winner: winner,
      me: side_json(@me, with_hand: true),
      opponent: side_json(@foe, with_hand: false),
      pending: pending_json,
      last_event: last_event_json,
      log: @game.log_lines(@me)
    )
  end

  private

  def state
    @game.state
  end

  def my_turn?
    @game.in_progress? && @game.turn == @me
  end

  # ルームコードは待機中のホスト本人にだけ見せる
  def room_code
    @game.waiting? && @me == "player" ? @game.room_code : nil
  end

  # 相手を待っている間は盤面がまだない
  def waiting_fields
    {
      turn_count: nil, is_my_turn: false, can_attack_this_turn: false, cpu_turn: false, winner: nil,
      me: nil, opponent: nil,
      pending: { spell: nil, spell_target: nil, attacker_index: nil },
      last_event: nil, log: []
    }
  end

  def winner
    return nil unless @game.finished?

    @game.winner == @me ? "me" : "opponent"
  end

  # 表示名は Web の対戦画面（games/show.html.erb）と同じ
  def name_for(side)
    if side == @me
      @game.cpu_mode? ? "あなた" : "#{@game.display_name(side)}（あなた）"
    else
      @game.cpu_mode? ? "相手プレイヤー" : @game.display_name(side)
    end
  end

  def side_json(side, with_hand:)
    json = {
      name: name_for(side),
      avatar_label: @game.avatar_label(side),
      hp: @game.hp_of(side),
      max_hp: side == "cpu" ? Game::CPU_START_HP : Game::PLAYER_START_HP,
      cost: @game.cost_of(side),
      max_cost: Card::MAX_COST,
      mana: @game.mana_of(side),
      max_mana: Game::MAX_MANA,
      deck_count: @game.deck_count(side),
      hand_count: @game.hand_count(side)
    }
    json[:hand] = hand_json if with_hand
    json[:field] = field_json(side)
    json
  end

  def hand_json
    blocked = !my_turn? || pending_spell_id.present? || pending_attacker_index.present?
    Array(state["#{@me}_hand"]).filter_map do |id|
      card = cards[id]
      next if card.nil?

      {
        card: card_json(card),
        playable: !blocked && @game.can_afford?(@me, card),
        action: card.monster? ? "play_card" : "select_spell"
      }
    end
  end

  def field_json(side)
    @game.field_monsters(side).map do |m|
      card = cards[m[:card].id] || m[:card]
      {
        index: m[:index],
        card: card_json(card),
        current_hp: m[:current_hp],
        max_hp: card.tier,
        atk: m[:atk],
        base_atk: card.attack,
        def: card.defense,
        attacked: m[:attacked] ? true : false,
        stunned_turns: m[:stunned].to_i
      }
    end
  end

  # 保留中の魔法・攻撃は自分の手番の時だけ返す
  def pending_json
    spell = pending_spell_id && cards[pending_spell_id]
    {
      spell: spell ? card_json(spell) : nil,
      spell_target: spell_target(spell),
      attacker_index: pending_attacker_index
    }
  end

  def pending_spell_id
    my_turn? ? state["pending_spell_id"] : nil
  end

  def pending_attacker_index
    my_turn? ? state["pending_attacker_index"] : nil
  end

  def spell_target(spell)
    case spell&.effect_target
    when "enemy_monster" then "opponent"
    when "self_monster" then "me"
    end
  end

  # target は行動した側から見た「相手側フィールド」の index（破壊された時は null）
  def last_event_json
    ev = @game.last_event
    return nil if ev.blank?

    {
      type: ev["type"],
      actor: ev["side"] == @me ? "me" : "opponent",
      index: ev["index"],
      target: ev["target"]
    }
  end

  def card_json(card)
    CardSerializer.new(card, @image_url_builder).as_json
  end

  # 自分の手札・両者の場・保留中の魔法のカードをまとめて読み込む（N+1 を避ける）
  def cards
    @cards ||= begin
      ids = Array(state["#{@me}_hand"]) +
            Array(state["player_field"]).map { |f| f["card_id"] } +
            Array(state["cpu_field"]).map { |f| f["card_id"] }
      ids << state["pending_spell_id"] if my_turn? && state["pending_spell_id"]
      Card.with_attached_image.where(id: ids.compact.uniq).index_by(&:id)
    end
  end
end
