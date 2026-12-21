# app/models/deck.rb
class Deck < ApplicationRecord
  belongs_to :user
  has_many :deck_cards, dependent: :destroy
  has_many :cards, through: :deck_cards

  MAX_CARDS = 25
  MIN_MONSTER = 5
  MIN_SPELL = 5
  MAX_TIER_300 = 2

  def monster_count
    cards.where(card_type: "monster").count
  end

  def spell_count
    cards.where(card_type: "spell").count
  end

  def tier_300_count
    cards.where(card_type: "monster", tier: 300).count
  end

  def total_count
    cards.count
  end

  def valid_for_battle?
    total_count <= MAX_CARDS &&
      monster_count >= MIN_MONSTER &&
      spell_count >= MIN_SPELL &&
      tier_300_count <= MAX_TIER_300
  end

  # 対戦ルールを満たしていない理由（日本語）。valid_for_battle? が true なら空配列。
  def rule_violations
    violations = []
    violations << "デッキが#{MAX_CARDS}枚を超えています" if total_count > MAX_CARDS
    violations << "モンスターが#{MIN_MONSTER}枚未満です" if monster_count < MIN_MONSTER
    violations << "魔法が#{MIN_SPELL}枚未満です" if spell_count < MIN_SPELL
    violations << "300族モンスターが#{MAX_TIER_300}枚を超えています" if tier_300_count > MAX_TIER_300
    violations
  end

  # カードを追加できない理由と、そのメッセージ（Web の alert と同じ文言）
  ADD_CARD_ERRORS = {
    already_in_deck: "すでにデッキに入っています",
    deck_full: "デッキは#{MAX_CARDS}枚までです",
    tier_300_limit: "300族モンスターは#{MAX_TIER_300}枚までです"
  }.freeze

  # カードをデッキに追加する。追加できたら nil、できなければ理由のシンボルを返す。
  def add_card(card)
    return :already_in_deck if cards.include?(card)
    return :deck_full if cards.count >= MAX_CARDS
    if card.monster? && card.tier == 300 && cards.where(card_type: "monster", tier: 300).count >= MAX_TIER_300
      return :tier_300_limit
    end

    cards << card
    nil
  end
end