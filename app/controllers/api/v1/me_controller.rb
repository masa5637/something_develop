module Api
  module V1
    class MeController < BaseController
      # GET /api/v1/me
      def show
        render json: { user: user_json(current_user) }
      end

      # DELETE /api/v1/me （アプリ内退会。App Store ガイドライン 5.1.1(v)）
      def destroy
        unless current_user.valid_password?(params[:password].to_s)
          raise Error.new(:unauthorized, "invalid_credentials", "パスワードが正しくありません")
        end

        current_user.destroy_account!
        head :no_content
      end
    end
  end
end
