class DeckSerializer
  def initialize(deck, image_url_builder, with_cards: false)
    @deck = deck
    @image_url_builder = image_url_builder
    @with_cards = with_cards
  end

  def as_json(*)
    json = {
      id: @deck.id,
      name: @deck.name,
      total_count: @deck.total_count,
      monster_count: @deck.monster_count,
      spell_count: @deck.spell_count,
      tier_300_count: @deck.tier_300_count,
      valid_for_battle: @deck.valid_for_battle?,
      rule_violations: @deck.rule_violations,
      card_ids: @deck.cards.order(:id).pluck(:id)
    }
    if @with_cards
      json[:cards] = @deck.cards.with_attached_image.order(:id).map { |c| CardSerializer.new(c, @image_url_builder).as_json }
    end
    json
  end
end
