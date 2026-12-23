# カード画像の「映す部分」。元の画像はそのままにして、表示のときに使う
#   image_x / image_y: 中心にしたい点（画像の左上からの % 。50/50 が真ん中）
#   image_zoom: 拡大率（1.0 で枠いっぱい）
class AddImageFocusToCards < ActiveRecord::Migration[7.1]
  def change
    add_column :cards, :image_x, :float, null: false, default: 50.0
    add_column :cards, :image_y, :float, null: false, default: 50.0
    add_column :cards, :image_zoom, :float, null: false, default: 1.0
  end
end
