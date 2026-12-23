module CardsHelper
  # カード画像の「映す部分」を表示に反映する style。
  # object-fit: cover の画像に付けると、image_x/image_y の点を中心に image_zoom 倍で映る。
  def card_image_style(card)
    x = card.image_x.to_f.clamp(0, 100).round(2)
    y = card.image_y.to_f.clamp(0, 100).round(2)
    zoom = card.image_zoom.to_f.clamp(1, Card::MAX_IMAGE_ZOOM).round(3)
    "object-position: #{x}% #{y}%; transform: scale(#{zoom}); transform-origin: #{x}% #{y}%;"
  end
end
