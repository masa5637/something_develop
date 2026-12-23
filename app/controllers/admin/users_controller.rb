module Admin
  # ユーザーの一覧・詳細・削除・管理者の切り替え
  class UsersController < BaseController
    before_action :set_user, only: [:show, :destroy, :toggle_admin]

    def index
      scope = User.order(created_at: :desc)
      if search_term.present?
        scope = scope.where("email ILIKE :q OR username ILIKE :q", q: like(search_term))
      end
      @users = paginate(scope)
      @card_counts = Card.where(user_id: @users.map(&:id)).group(:user_id).count
      ids = @users.map(&:id)
      as_host = Game.where(user_id: ids).group(:user_id).count
      as_guest = Game.where(guest_id: ids).group(:guest_id).count
      @game_counts = as_host.merge(as_guest) { |_id, a, b| a + b }
    end

    def show
      @cards = @user.cards.order(:created_at)
      @decks = @user.decks.includes(:cards).order(:created_at)
      @games = Game.involving(@user).includes(:user, :guest).order(created_at: :desc).limit(20)
      finished = Game.involving(@user).where(status: "finished").to_a
      @wins = finished.count { |g| g.winner.present? && g.winner == g.side_for(@user) }
      @losses = finished.size - @wins
    end

    def destroy
      if @user == current_user
        redirect_to admin_user_path(@user), alert: "自分のアカウントは管理画面から削除できません"
      elsif @user.cpu_bot?
        redirect_to admin_user_path(@user), alert: "CPU のアカウントは削除できません（CPU 対戦が使えなくなるため）"
      else
        @user.destroy_account!
        redirect_to admin_users_path, notice: "#{@user.email} を削除しました"
      end
    end

    def toggle_admin
      if @user == current_user
        redirect_to admin_user_path(@user), alert: "自分を管理者から外すことはできません"
      else
        @user.update!(admin: !@user.admin?)
        redirect_to admin_user_path(@user),
                    notice: @user.admin? ? "#{@user.email} を管理者にしました" : "#{@user.email} を管理者から外しました"
      end
    end

    private

    def set_user
      @user = User.find(params[:id])
    end
  end
end
