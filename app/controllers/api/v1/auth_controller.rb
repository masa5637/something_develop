module Api
  module V1
    class AuthController < BaseController
      skip_before_action :authenticate!, only: [:sign_up, :sign_in]

      INVALID_CREDENTIALS = "メールアドレスまたはパスワードが正しくありません".freeze

      # POST /api/v1/auth/sign_up
      def sign_up
        user = User.new(
          email: params[:email],
          password: params[:password],
          password_confirmation: params[:password_confirmation],
          username: params[:username]
        )
        return render_validation_errors(user) unless user.save

        render_token(user, status: :created)
      end

      # POST /api/v1/auth/sign_in
      def sign_in
        user = User.find_for_authentication(email: params[:email].to_s)
        valid = user.present? &&
                !user.cpu_bot? &&
                user.active_for_authentication? &&
                user.valid_password?(params[:password].to_s)
        raise Error.new(:unauthorized, "invalid_credentials", INVALID_CREDENTIALS) unless valid

        render_token(user, status: :ok)
      end

      # DELETE /api/v1/auth/sign_out （使っているトークンだけ無効にする）
      def sign_out
        current_api_token.destroy!
        head :no_content
      end

      private

      def render_token(user, status:)
        token, raw = ApiToken.issue!(user: user, name: params[:device_name])
        render json: {
          token: raw,
          token_type: "Bearer",
          expires_at: token.expires_at.iso8601,
          user: { id: user.id, email: user.email, username: user.username }
        }, status: status
      end
    end
  end
end
