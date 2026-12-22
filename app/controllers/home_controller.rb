class HomeController < ApplicationController
  RECENT_GAMES = 5

  def index
    return unless user_signed_in?

    @cards = current_user.cards
    @decks = current_user.decks.includes(:cards).order(:created_at).to_a

    games = Game.involving(current_user)
    @current_game = games.where(status: %w[in_progress waiting]).order(updated_at: :desc).first

    finished = games.where(status: "finished").includes(:user, :guest).order(updated_at: :desc).to_a
    results = finished.map { |g| g.winner == g.side_for(current_user) }
    @wins = results.count(true)
    @losses = results.count(false)
    @recent_games = finished.first(RECENT_GAMES)
  end
end
