# 管理画面の表示用
module AdminHelper
  def admin_user_name(user)
    return "—" if user.nil?

    user.username.presence || user.email
  end

  # 「CPU対戦（中）」「オンライン: A vs B」「ランダムマッチ待ち」など
  def admin_game_label(game)
    if game.cpu_mode?
      "CPU対戦（#{Game::DIFFICULTIES[game.difficulty]}）"
    elsif game.matchmaking?
      "ランダムマッチ待ち"
    elsif game.waiting?
      "部屋 #{game.room_code}（相手待ち）"
    else
      "オンライン"
    end
  end

  # 勝った人の名前（CPU 戦で CPU が勝ったら「CPU」）
  def admin_winner_name(game)
    return "CPU" if game.cpu_mode? && game.winner == "cpu"

    admin_user_name(game.winner == "player" ? game.user : game.guest)
  end

  def admin_game_status(game)
    label = Admin::GamesController::STATUSES.fetch(game.status, game.status)
    css = { "in_progress" => "ds-badge--ok", "waiting" => "", "finished" => "admin-badge--muted" }[game.status]
    tag.span(label, class: "ds-badge #{css}")
  end

  def admin_time(time)
    time&.in_time_zone("Tokyo")&.strftime("%Y/%m/%d %H:%M")
  end

  # ページ送り（前へ / n / m ページ / 次へ）。検索条件は残す
  def admin_pager
    return if @last_page.to_i <= 1

    keep = request.query_parameters.except("page")
    tag.nav(class: "admin-pager", aria: { label: "ページ" }) do
      safe_join([
        (link_to("‹ 前へ", url_for(keep.merge(page: @page - 1)), class: "ds-btn ds-btn--secondary ds-btn--sm") if @page > 1),
        tag.span("#{@page} / #{@last_page} ページ（#{@total}件）", class: "admin-pager__info"),
        (link_to("次へ ›", url_for(keep.merge(page: @page + 1)), class: "ds-btn ds-btn--secondary ds-btn--sm") if @page < @last_page)
      ].compact)
    end
  end
end
