module Api
  module V1
    # ロビー（対戦の開始・部屋）と対戦中の操作。
    # 対戦ルールは書き直さず、すべて Game モデルの既存メソッドを呼ぶ。
    class GamesController < BaseController
      LOBBY_ACTIONS = [:index, :current, :create, :create_room, :join_room, :random_match].freeze
      before_action :set_game, except: LOBBY_ACTIONS

      RECENT_LIMIT = 20

      # ---- ロビー ----

      # GET /api/v1/games （終了した最近の対戦）
      def index
        games = participating_games.where(status: "finished")
                                   .includes(:user, :guest)
                                   .order(updated_at: :desc)
                                   .limit(RECENT_LIMIT)
        render json: { games: games.map { |g| recent_game_json(g) } }
      end

      # GET /api/v1/games/current （進行中・待機中の最新の対戦）
      def current
        game = participating_games.where(status: %w[in_progress waiting]).order(updated_at: :desc).first
        render json: { game: game && game_json(game, game.side_for(current_user)) }
      end

      # POST /api/v1/games （CPU 戦）
      # Web と同じく、デッキの対戦ルール（valid_for_battle?）はチェックしない。
      def create
        difficulty = params[:difficulty].to_s
        unless Game::DIFFICULTIES.key?(difficulty)
          raise Error.new(422, "invalid_difficulty", "難易度が正しくありません",
                          { allowed: Game::DIFFICULTIES.keys })
        end

        deck = current_user.decks.find(params[:deck_id])
        game = begin
          Game.start_for(user: current_user, deck: deck, difficulty: difficulty)
        rescue ActiveRecord::RecordNotFound
          raise Error.new(:service_unavailable, "cpu_deck_missing",
                          "CPU のデッキが見つかりません。サーバーで rails db:seed を実行してください")
        end

        render json: { game: game_json(game, "player") }, status: :created
      end

      # POST /api/v1/games/rooms （オンライン対戦の部屋を作る）
      def create_room
        deck = current_user.decks.find_by(id: params[:deck_id])
        join_error!(:deck_required) if deck.nil?
        join_error!(:deck_invalid) unless deck.valid_for_battle?

        game = Game.create_room!(user: current_user, deck: deck)
        render json: { game: game_json(game, "player") }, status: :created
      end

      # POST /api/v1/games/rooms/join （ルームコードで参加。Web と同じ Game.join_by_code）
      def join_room
        deck = current_user.decks.find_by(id: params[:deck_id])
        result = Game.join_by_code(code: params[:room_code], guest: current_user, deck: deck)
        join_error!(result.error) if result.error

        render json: { game: game_json(result.game, result.game.side_for(current_user)) }
      end

      # POST /api/v1/games/rooms/random （知らない人とランダムで対戦。Web と同じ Game.random_match!）
      # 相手が見つかれば 200（対戦中）、見つからなければ 201（待機中の部屋を作った）
      def random_match
        deck = current_user.decks.find_by(id: params[:deck_id])
        result = Game.random_match!(user: current_user, deck: deck)
        join_error!(result.error) if result.error

        game = result.game
        render json: { game: game_json(game, game.side_for(current_user)) },
               status: result.matched ? :ok : :created
      end

      # DELETE /api/v1/games/:id （待機中の部屋を閉じる）
      # 閉じるのと同時に相手が参加した場合に、始まった対戦を消さないよう、行をロックして確認し直す
      def destroy
        closed = @game.with_lock { @game.waiting? && @side == "player" && @game.destroy }
        unless closed
          raise Error.new(:conflict, "cannot_close", "この部屋は閉じられません（待機中の部屋のホストだけが閉じられます）")
        end

        head :no_content
      end

      # ---- 対戦 ----

      def show
        @game.mark_host_seen! if @game.waiting? && @side == "player"
        render_game
      end

      # 軽い確認用。version が変わった時だけ show を呼ぶ。
      def poll
        @game.mark_host_seen! if @game.waiting? && @side == "player"
        render json: {
          version: @game.updated_at.utc.iso8601(6),
          status: @game.status,
          is_my_turn: @game.in_progress? && @game.turn == @side,
          cpu_turn: @game.cpu_mode? && @game.in_progress? && @game.turn == "cpu"
        }
      end

      def play_card
        act { @game.play_card(@side, int_param(:card_id)) }
      end

      def select_spell
        act { @game.select_spell(@side, int_param(:card_id)) }
      end

      def confirm_spell_target
        act { @game.confirm_spell_target(@side, int_param(:target_index)) }
      end

      def cancel_spell
        act { @game.cancel_spell(@side) }
      end

      def select_attacker
        act { @game.select_attacker(@side, int_param(:attacker_index)) }
      end

      def confirm_attack_target
        act { @game.confirm_attack_target(@side, int_param(:target_index)) }
      end

      def cancel_attack
        act { @game.cancel_attack(@side) }
      end

      def attack
        act { @game.attack(@side, int_param(:attacker_index), int_param(:target_index, required: false)) }
      end

      def end_turn
        act { @game.end_turn(@side) }
      end

      def cpu_step
        unless @game.cpu_mode?
          raise Error.new(422, "not_cpu_game", "CPU 戦ではありません")
        end

        act(require_turn: false) { @game.cpu_step }
      end

      def surrender
        act(require_turn: false) { @game.surrender(@side) }
      end

      private

      # 参加者（ホストかゲスト）だけが見られる。それ以外は存在を隠して 404。
      def set_game
        @game = Game.find(params[:id])
        @side = @game.side_for(current_user)
        raise ActiveRecord::RecordNotFound if @side.nil?
      end

      def participating_games
        Game.where(user_id: current_user.id).or(Game.where(guest_id: current_user.id))
      end

      # Web の act と同じく行ロックの中で実行する。
      # チェックの順番: 対戦中か（409）→ 自分の手番か（409）→ パラメータ（422）→ モデルのメソッド
      def act(require_turn: true)
        @game.with_lock do
          unless @game.in_progress?
            raise Error.new(:conflict, "game_not_in_progress", "対戦中ではありません")
          end
          if require_turn && @game.turn != @side
            raise Error.new(:conflict, "not_your_turn", "あなたのターンではありません")
          end

          yield
        end
        render_game
      end

      def render_game
        render json: { game: game_json(@game.reload, @side) }
      end

      def int_param(name, required: true)
        value = params[name]
        if value.blank?
          raise ActionController::ParameterMissing, name if required

          return nil
        end
        Integer(value.to_s, 10)
      rescue ArgumentError
        raise Error.new(422, "parameter_invalid", "#{name} は整数で指定してください", { param: name.to_s })
      end

      def join_error!(error)
        status = error == :room_not_found ? :not_found : 422
        raise Error.new(status, error.to_s, ::GamesController::JOIN_ROOM_MESSAGES.fetch(error))
      end

      def recent_game_json(game)
        side = game.side_for(current_user)
        foe = game.foe_of(side)
        {
          id: game.id,
          mode: game.mode,
          difficulty: game.difficulty,
          opponent_name: game.cpu_mode? ? "相手プレイヤー" : game.display_name(foe),
          result: game.winner == side ? "win" : "lose",
          finished_at: game.updated_at.utc.iso8601
        }
      end
    end
  end
end
