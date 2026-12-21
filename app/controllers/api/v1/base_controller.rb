# iOS アプリ用 JSON API の共通処理。
# セッションや Cookie は使わず、Authorization: Bearer <token> だけで認証する。
module Api
  module V1
    class BaseController < ActionController::API
      include ActionController::HttpAuthentication::Token::ControllerMethods

      # API の処理を途中で止めてエラーを返すための例外
      class Error < StandardError
        attr_reader :status, :code, :details

        def initialize(status, code, message, details = {})
          super(message)
          @status = status
          @code = code
          @details = details
        end
      end

      rescue_from ActiveRecord::RecordNotFound do
        render_error(:not_found, "not_found", "見つかりません")
      end

      rescue_from ActionController::ParameterMissing do |e|
        render_error(422, "parameter_missing", "必要なパラメータがありません: #{e.param}",
                     { param: e.param.to_s })
      end

      rescue_from ActiveRecord::RecordInvalid do |e|
        render_validation_errors(e.record)
      end

      rescue_from Error do |e|
        response.headers["WWW-Authenticate"] = "Bearer" if e.status == :unauthorized
        render_error(e.status, e.code, e.message, e.details)
      end

      before_action :authenticate!

      private

      attr_reader :current_user, :current_api_token

      def authenticate!
        token = authenticate_with_http_token { |raw, _options| ApiToken.authenticate(raw) }
        raise Error.new(:unauthorized, "unauthorized", "ログインが必要です") if token.nil?

        token.touch_last_used!
        @current_api_token = token
        @current_user = token.user
      end

      def forbidden!(message = "この操作はできません")
        raise Error.new(:forbidden, "forbidden", message)
      end

      def render_error(status, code, message, details = {})
        render json: { error: { code: code, message: message, details: details } }, status: status
      end

      def render_validation_errors(record)
        render_error(422, "validation_failed", record.errors.full_messages.join("、"),
                     { messages: record.errors.full_messages, fields: record.errors.to_hash })
      end

      # ---- 画像 URL ----
      # ホストはリクエストから取る。環境変数 APP_HOST があればそれを優先する
      # （例: "arcana.example.jp" → https、"http://localhost:3000" のようにスキームも指定可）。
      def image_url_builder
        @image_url_builder ||= ->(attachment) { rails_blob_url(attachment, **asset_url_options) }
      end

      def asset_url_options
        host = ENV["APP_HOST"].presence
        return {} if host.nil?

        uri = URI.parse(host.include?("://") ? host : "https://#{host}")
        options = { protocol: uri.scheme, host: uri.host }
        options[:port] = uri.port unless uri.port == uri.default_port
        options
      end

      def card_json(card)
        CardSerializer.new(card, image_url_builder).as_json
      end

      def deck_json(deck, with_cards: false)
        DeckSerializer.new(deck, image_url_builder, with_cards: with_cards).as_json
      end

      def game_json(game, side)
        GameStateSerializer.new(game, side, image_url_builder).as_json
      end

      def user_json(user)
        { id: user.id, email: user.email, username: user.username, created_at: user.created_at.iso8601 }
      end
    end
  end
end
