class GamesController < ApplicationController
  before_action :authenticate_user!
  before_action :set_game, except: [:create, :create_room, :join_room, :random_match]

  DECK_RULE_MESSAGE = "このデッキは対戦ルールを満たしていません（モンスター5枚以上・魔法5枚以上・300族2枚まで・#{Deck::MAX_CARDS}枚以内）".freeze

  # ---- 対戦の開始 ----

  def create
    deck = current_user.decks.find(params[:deck_id])
    @game = Game.start_for(user: current_user, deck: deck, difficulty: params[:difficulty])
    redirect_to game_path(@game)
  end

  def create_room
    deck = current_user.decks.find_by(id: params[:deck_id])
    return redirect_to(lobby_index_path, alert: "デッキを選んでください") if deck.nil?
    return redirect_to(lobby_index_path, alert: DECK_RULE_MESSAGE) unless deck.valid_for_battle?

    game = Game.create_room!(user: current_user, deck: deck)
    redirect_to game_path(game)
  end

  # ルーム参加のエラーごとの alert（API でも同じ文言を使う）
  JOIN_ROOM_MESSAGES = {
    deck_required: "デッキを選んでください",
    deck_invalid: DECK_RULE_MESSAGE,
    room_not_found: "ルームが見つかりません。コードを確認してください",
    own_room: "自分で作った部屋には参加できません"
  }.freeze

  # 知らない人とランダムで対戦する（相手がいれば参加、いなければ待機中の部屋を作って待つ）
  def random_match
    deck = current_user.decks.find_by(id: params[:deck_id])
    result = Game.random_match!(user: current_user, deck: deck)

    if result.error
      redirect_to lobby_index_path, alert: JOIN_ROOM_MESSAGES.fetch(result.error)
    else
      redirect_to game_path(result.game)
    end
  end

  def join_room
    deck = current_user.decks.find_by(id: params[:deck_id])
    result = Game.join_by_code(code: params[:room_code], guest: current_user, deck: deck)

    if result.error
      redirect_to lobby_index_path, alert: JOIN_ROOM_MESSAGES.fetch(result.error)
    else
      redirect_to game_path(result.game)
    end
  end

  # ---- 表示 ----

  def show
    return unless @game.waiting?

    @game.mark_host_seen! if @side == "player"
    render :waiting
  end

  # 画面が2秒ごとに呼び出して、盤面が変わったかを確認する
  def poll
    @game.mark_host_seen! if @game.waiting? && @side == "player"
    render json: { version: @game.updated_at.utc.iso8601(6), status: @game.status, turn: @game.turn }
  end

  # 相手が来る前の部屋を閉じる
  def destroy
    # 閉じるのと同時に相手が参加した場合に、始まった対戦を消さないよう、行をロックして確認し直す
    closed = @game.with_lock { @game.waiting? && @game.user_id == current_user.id && @game.destroy }

    if closed
      redirect_to lobby_index_path, notice: closed.state["matchmaking"] ? "ランダムマッチをやめました" : "部屋を閉じました"
    else
      redirect_to game_path(@game)
    end
  end

  # ---- 対戦中の操作（すべて自分の側 @side として実行） ----

  def play_card
    act { @game.play_card(@side, params[:card_id].to_i) }
  end

  def attack
    act { @game.attack(@side, params[:attacker_index].to_i, params[:target_index].presence&.to_i) }
  end

  def end_turn
    act { @game.end_turn(@side) }
  end

  def surrender
    act { @game.surrender(@side) }
  end

  def cpu_step
    act { @game.cpu_step }
  end

  def select_spell
    act { @game.select_spell(@side, params[:card_id].to_i) }
  end

  def confirm_spell_target
    act { @game.confirm_spell_target(@side, params[:target_index].to_i) }
  end

  def cancel_spell
    act { @game.cancel_spell(@side) }
  end

  def select_attacker
    act { @game.select_attacker(@side, params[:attacker_index].to_i) }
  end

  def confirm_attack_target
    act { @game.confirm_attack_target(@side, params[:target_index].to_i) }
  end

  def cancel_attack
    act { @game.cancel_attack(@side) }
  end

  private

  # 参加者（ホストかゲスト）だけが見られる
  def set_game
    @game = Game.find(params[:id])
    @side = @game.side_for(current_user)
    raise ActiveRecord::RecordNotFound, "対戦が見つかりません" if @side.nil?
  end

  # 2人が同時に操作しても壊れないよう、DBの行をロックして実行する
  def act
    @game.with_lock { yield }
    redirect_to game_path(@game)
  end
end