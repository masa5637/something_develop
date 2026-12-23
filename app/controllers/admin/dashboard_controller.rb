module Admin
  # 利用状況の数字
  class DashboardController < BaseController
    def index
      players = User.where.not(email: User::CPU_EMAIL)
      @stats = {
        users: players.count,
        new_users_week: players.where(created_at: 7.days.ago..).count,
        cards: Card.count,
        decks: Deck.count,
        games_cpu: Game.where(mode: "cpu").count,
        games_online: Game.where(mode: "online").where.not(status: "waiting").count,
        games_today: Game.where(created_at: 24.hours.ago..).count,
        in_progress: Game.where(status: "in_progress").count,
        waiting_rooms: Game.where(status: "waiting").where.not(room_code: nil).count,
        matchmaking: Game.waiting_matchmaking
                         .where("(state->>'host_seen_at')::timestamptz > ?", Game::MATCHMAKING_ALIVE.ago).count
      }
      @recent_users = players.order(created_at: :desc).limit(5)
      @recent_games = Game.includes(:user, :guest).order(created_at: :desc).limit(8)
    end
  end
end
