class Card < ApplicationRecord
  belongs_to :user
  has_one_attached :image
  has_many :deck_cards, dependent: :destroy

  TIERS = [300, 200, 150, 100].freeze

  # ---- コスト設定（ここを変えれば全体のバランスが変わる） ----
  MAX_COST = 10
  MAX_EFFECT_VALUE = 300

  # 画像の拡大率の上限（映す部分の調整）
  MAX_IMAGE_ZOOM = 3.0

  # モンスター：族ごとのコスト
  MONSTER_COSTS = { 100 => 1, 150 => 2, 200 => 3, 300 => 5 }.freeze

  EFFECT_TARGETS = {
    "enemy_monster"     => "相手モンスター1体",
    "enemy_all_monster" => "相手モンスター全体",
    "self_monster"      => "自分のモンスター1体",
    "enemy_player"      => "相手プレイヤー（HP）",
    "self_player"       => "自分のプレイヤー（HP）"
  }.freeze

  # 魔法：対象のコスト
  TARGET_COSTS = {
    "enemy_monster"     => 1,
    "enemy_all_monster" => 2,
    "self_monster"      => 0,
    "enemy_player"      => 1,
    "self_player"       => 0
  }.freeze

  EFFECT_ACTIONS = {
    "destroy"  => "破壊（即死）させる",
    "damage"   => "ダメージを与える",
    "heal"     => "HPを回復させる",
    "atk_up"   => "ATKを上昇させる",
    "atk_down" => "ATKを下降させる"
  }.freeze

  # 魔法：効果のコスト
  ACTION_COSTS = {
    "destroy"  => 3
  }.freeze

  # 数値のある効果（ダメージ・回復・ATK 上昇・下降）のマナは数値で決まる:
  # 1〜50 は 0、51〜100 は 1、… 251〜300 は 5
  VALUE_COST_ACTIONS = %w[damage heal atk_up atk_down].freeze
  VALUE_COST_STEP = 50

  def self.action_cost(action, value)
    if VALUE_COST_ACTIONS.include?(action)
      [value.to_i - 1, 0].max / VALUE_COST_STEP
    else
      ACTION_COSTS.fetch(action, 0)
    end
  end

  # 数値指定が必要な効果
  ACTIONS_REQUIRE_VALUE = %w[damage heal atk_up atk_down].freeze

  # プレイヤー（HP）が対象のときに選べる効果（破壊や ATK の上下はモンスターにしか意味がない）
  PLAYER_TARGETS = %w[enemy_player self_player].freeze
  PLAYER_ACTIONS = %w[damage heal].freeze

  validates :name, presence: true
  validates :card_type, inclusion: { in: %w[monster spell] }
  validate :image_must_be_appropriate
  validates :image_x, :image_y, numericality: { greater_than_or_equal_to: 0, less_than_or_equal_to: 100 }
  validates :image_zoom, numericality: { greater_than_or_equal_to: 1, less_than_or_equal_to: MAX_IMAGE_ZOOM }

  with_options if: -> { card_type == "monster" } do
    validates :tier, inclusion: { in: TIERS }
    validates :attack, :defense, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
    validate :stats_match_tier
  end

  with_options if: -> { card_type == "spell" } do
    validates :effect_target, inclusion: { in: EFFECT_TARGETS.keys }
    validates :effect_action, inclusion: { in: EFFECT_ACTIONS.keys }
    validates :effect_value,
              presence: true,
              numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: MAX_EFFECT_VALUE },
              if: -> { ACTIONS_REQUIRE_VALUE.include?(effect_action) }
    validate :action_must_suit_player_target
  end

  def monster?
    card_type == "monster"
  end

  def spell?
    card_type == "spell"
  end

  # 召喚・発動に必要なコスト
  def cost
    if monster?
      MONSTER_COSTS.fetch(tier, 1)
    else
      TARGET_COSTS.fetch(effect_target, 0) + Card.action_cost(effect_action, effect_value)
    end
  end

  def effect_description
    return nil unless spell?
    target_text = EFFECT_TARGETS[effect_target]
    action_text = EFFECT_ACTIONS[effect_action]
    if ACTIONS_REQUIRE_VALUE.include?(effect_action)
      "#{target_text}に#{effect_value}の#{action_text}"
    else
      "#{target_text}を#{action_text}"
    end
  end

  # このカードのコピーを作って保存する（画像は同じ blob を付け直す）。
  # 保存できたかどうかは戻り値の persisted? と errors で確認する。
  def duplicate
    copy = dup
    copy.image.attach(image.blob) if image.attached?
    copy.save
    copy
  end

  private

  # 新しくアップロードされた画像だけを AI で判定する（コピー時など既存の画像は対象外）
  def image_must_be_appropriate
    change = attachment_changes["image"]
    return unless change.is_a?(ActiveStorage::Attached::Changes::CreateOne)

    bytes, content_type = pending_image_data(change.attachable)
    return if bytes.nil?

    result = ImageModerator.check(bytes, content_type)
    errors.add(:image, :inappropriate) if result.rejected?
  end

  def pending_image_data(attachable)
    io, content_type =
      if attachable.is_a?(Hash)
        [attachable[:io], attachable[:content_type]]
      elsif attachable.respond_to?(:read) && attachable.respond_to?(:content_type)
        [attachable, attachable.content_type] # フォームからのアップロード
      end
    return nil unless io.respond_to?(:read)

    data = io.read
    io.rewind if io.respond_to?(:rewind)
    [data, content_type.to_s]
  end

  def stats_match_tier
    return if attack.nil? || defense.nil? || tier.nil?
    if attack + defense != tier
      errors.add(:base, "攻撃力と防御力の合計は#{tier}族と一致させてください（現在: #{attack + defense}）")
    end
  end

  # 自分・相手プレイヤーが対象なら、ダメージと回復だけ
  def action_must_suit_player_target
    return unless PLAYER_TARGETS.include?(effect_target)
    return if effect_action.blank? || PLAYER_ACTIONS.include?(effect_action)

    errors.add(:effect_action, :not_for_player)
  end
end