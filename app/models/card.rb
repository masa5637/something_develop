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
    "atk_down" => "ATKを下降させる",
    "drain"    => "ダメージを与え、同じだけ自分のHPを回復する",
    "draw"     => "カードを引く",
    "reattack" => "もう一度攻撃できるようにする",
    "stun"     => "行動不能にする"
  }.freeze

  # 効果ごとに選べる対象（意味のない組み合わせは作れない）
  MONSTER_TARGETS = %w[enemy_monster enemy_all_monster self_monster].freeze
  ACTION_TARGETS = {
    "destroy"  => MONSTER_TARGETS,
    "damage"   => EFFECT_TARGETS.keys,
    "heal"     => EFFECT_TARGETS.keys,
    "atk_up"   => MONSTER_TARGETS,
    "atk_down" => MONSTER_TARGETS,
    "drain"    => %w[enemy_monster enemy_player],
    "draw"     => %w[self_player],
    "reattack" => %w[self_monster],
    "stun"     => %w[enemy_monster enemy_all_monster]
  }.freeze

  # 魔法：効果のコスト（数値で変わらないもの）
  ACTION_COSTS = {
    "destroy"  => 3,
    "reattack" => 2
  }.freeze

  # 数値のある効果（ダメージ・回復・ATK 上昇・下降・吸収）のマナは数値で決まる:
  # 1〜50 は 0、51〜100 は 1、… 251〜300 は 5。吸収はさらに +1
  VALUE_COST_ACTIONS = %w[damage heal atk_up atk_down drain].freeze
  VALUE_COST_STEP = 50
  VALUE_COST_EXTRA = { "drain" => 1 }.freeze

  # 枚数・ターン数を選ぶ効果。マナは選んだ数と同じ
  COUNT_ACTIONS = { "draw" => "枚数", "stun" => "ターン数" }.freeze
  MAX_COUNT = 3

  def self.action_cost(action, value)
    if VALUE_COST_ACTIONS.include?(action)
      [value.to_i - 1, 0].max / VALUE_COST_STEP + VALUE_COST_EXTRA.fetch(action, 0)
    elsif COUNT_ACTIONS.key?(action)
      value.to_i
    else
      ACTION_COSTS.fetch(action, 0)
    end
  end

  # 効果の数値の上限（枚数・ターン数は 3、それ以外は 300）
  def self.max_value_for(action)
    COUNT_ACTIONS.key?(action) ? MAX_COUNT : MAX_EFFECT_VALUE
  end

  # 数値指定が必要な効果
  ACTIONS_REQUIRE_VALUE = %w[damage heal atk_up atk_down drain draw stun].freeze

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
              numericality: { only_integer: true, greater_than: 0, less_than_or_equal_to: ->(card) { Card.max_value_for(card.effect_action) } },
              if: -> { ACTIONS_REQUIRE_VALUE.include?(effect_action) }
    validate :action_must_suit_target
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
    case effect_action
    when "draw"     then "カードを#{effect_value}枚引く"
    when "stun"     then "#{target_text}を#{effect_value}ターン行動不能にする"
    when "drain"    then "#{target_text}に#{effect_value}のダメージを与え、同じだけ自分のHPを回復する"
    when "reattack" then "#{target_text}をもう一度攻撃できるようにする"
    else
      if ACTIONS_REQUIRE_VALUE.include?(effect_action)
        "#{target_text}に#{effect_value}の#{action_text}"
      else
        "#{target_text}を#{action_text}"
      end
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
  # 効果ごとに決まった対象だけ選べる（例: プレイヤーにはダメージ・回復・吸収・ドローだけ）
  def action_must_suit_target
    allowed = ACTION_TARGETS[effect_action]
    return if allowed.nil? || effect_target.blank? || allowed.include?(effect_target)

    errors.add(:effect_action, :not_for_target)
  end
end