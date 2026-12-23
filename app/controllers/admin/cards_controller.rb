module Admin
  # 全ユーザーのカードの一覧・削除（不適切な名前や画像のカードを消す）
  class CardsController < BaseController
    def index
      scope = Card.includes(:user, image_attachment: :blob).order(created_at: :desc)
      scope = scope.where("cards.name ILIKE ?", like(search_term)) if search_term.present?
      scope = scope.where(card_type: params[:type]) if %w[monster spell].include?(params[:type])
      scope = scope.joins(:image_attachment) if params[:with_image] == "1"
      @cards = paginate(scope)
    end

    def destroy
      card = Card.find(params[:id])
      back = request.referer.presence || admin_cards_path

      if card.user.cpu_bot?
        redirect_to back, alert: "CPU のカードは削除できません（CPU 対戦が使えなくなるため）"
      elsif Game.in_progress_using_card?(card.id)
        redirect_to back, alert: "「#{card.name}」は対戦中のゲームで使われているため、今は削除できません"
      else
        card.destroy
        redirect_to back, notice: "「#{card.name}」を削除しました"
      end
    end
  end
end
