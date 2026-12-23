# カード1枚の JSON。image_url_builder は Active Storage の添付から絶対 URL を作る lambda。
class CardSerializer
  def initialize(card, image_url_builder)
    @card = card
    @image_url_builder = image_url_builder
  end

  def as_json(*)
    monster = @card.monster?
    {
      id: @card.id,
      name: @card.name,
      card_type: @card.card_type,
      tier: monster ? @card.tier : nil,
      attack: monster ? @card.attack : nil,
      defense: monster ? @card.defense : nil,
      effect_target: monster ? nil : @card.effect_target,
      effect_action: monster ? nil : @card.effect_action,
      effect_value: monster ? nil : @card.effect_value,
      effect_description: @card.effect_description,
      cost: @card.cost,
      cost_resource: monster ? "cost" : "mana",
      image_url: @card.image.attached? ? @image_url_builder.call(@card.image) : nil,
      image_focus: { x: @card.image_x, y: @card.image_y, zoom: @card.image_zoom },
      created_at: @card.created_at&.iso8601,
      updated_at: @card.updated_at&.iso8601
    }
  end
end
