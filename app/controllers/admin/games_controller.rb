module Admin
  # 対戦の一覧・終了（放置された対戦や待機中の部屋を片付ける）
  class GamesController < BaseController
    STATUSES = { "in_progress" => "対戦中", "waiting" => "待機中", "finished" => "終了" }.freeze

    def index
      scope = Game.includes(:user, :guest).order(updated_at: :desc)
      scope = scope.where(status: params[:status]) if STATUSES.key?(params[:status])
      scope = scope.where(mode: params[:mode]) if %w[cpu online].include?(params[:mode])
      @games = paginate(scope)
    end

    # 対戦中・待機中の対戦を削除して終わらせる。終了した対戦（戦績）は消さない。
    def destroy
      game = Game.find(params[:id])
      ended = game.with_lock { !game.finished? && game.destroy }

      if ended
        redirect_to admin_games_path(status: params[:status]), notice: "対戦 ##{game.id} を終了しました"
      else
        redirect_to admin_games_path(status: params[:status]), alert: "終了した対戦は削除できません（戦績が変わるため）"
      end
    end
  end
end
