module ApplicationHelper
  # アイコン（public/arcana-icons.svg のシンボル）を表示する
  #   icon("home") → <svg><use href="/arcana-icons.svg#icon-home"></svg>
  def icon(name, size: 20, css: nil)
    tag.svg(width: size, height: size, class: ["ds-icon", css].compact.join(" "), "aria-hidden": "true") do
      tag.use(href: "/arcana-icons.svg#icon-#{name}")
    end
  end

  # 画像がないカードの絵の部分に出す「ルーン文字」。
  # カード名の最初の漢字、漢字がなければ最初の1文字（データは変えず、表示だけ）。
  def card_rune(card)
    name = card.name.to_s
    name[/\p{Han}/] || name.strip[0] || "札"
  end

  # ヘッダーのナビで今いる場所を判定する
  def nav_section
    return :admin if controller_path.start_with?("admin/")

    case controller_name
    when "home" then :home
    when "lobby", "games" then :battle
    when "cards" then :cards
    when "decks" then :decks
    end
  end

  # HP バーの色分け（ds-hp の is-mid / is-low）
  def hp_level(hp, max)
    ratio = max.to_f.positive? ? hp.to_f / max : 0
    return "is-low" if ratio <= 0.3
    return "is-mid" if ratio <= 0.6
    ""
  end

  def hp_percent(hp, max)
    return 0 unless max.to_f.positive?
    (hp.to_f / max * 100).clamp(0, 100).round(1)
  end
end
