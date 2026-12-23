module Api
  module V1
    class CardsController < BaseController
      before_action :set_card, only: [:show, :update, :destroy, :duplicate]
      before_action :check_image, only: [:create, :update]

      IMAGE_CONTENT_TYPES = %w[image/jpeg image/png image/heic image/webp].freeze
      MAX_IMAGE_SIZE = 5.megabytes

      def index
        cards = current_user.cards.with_attached_image.order(:id)
        render json: { cards: cards.map { |c| card_json(c) } }
      end

      def show
        render json: { card: card_json(@card) }
      end

      def create
        card = current_user.cards.new(card_params)
        return render_validation_errors(card) unless card.save

        render json: { card: card_json(card) }, status: :created
      end

      def update
        return render_validation_errors(@card) unless @card.update(card_params)

        render json: { card: card_json(@card) }
      end

      def destroy
        @card.destroy
        head :no_content
      end

      # POST /api/v1/cards/:id/duplicate （Web の「複製」と同じ処理）
      def duplicate
        copy = @card.duplicate
        return render_validation_errors(copy) unless copy.persisted?

        render json: { card: card_json(copy) }, status: :created
      end

      private

      def set_card
        @card = current_user.cards.find(params[:id])
      end

      # 許可するパラメータは Web の CardsController#card_params と同じ
      def card_params
        params.require(:card).permit(:name, :card_type, :image, :tier, :attack, :defense, :effect_target, :effect_action, :effect_value,
                                     :image_x, :image_y, :image_zoom)
      end

      # 画像のチェックは API だけで行う（モデルのバリデーションは変えない）
      def check_image
        image = params.dig(:card, :image)
        return if image.blank?

        valid = image.is_a?(ActionDispatch::Http::UploadedFile) &&
                IMAGE_CONTENT_TYPES.include?(image.content_type) &&
                image.size <= MAX_IMAGE_SIZE
        return if valid

        raise Error.new(422, "invalid_image",
                        "画像は JPEG / PNG / HEIC / WebP で、5MB 以下にしてください",
                        { content_types: IMAGE_CONTENT_TYPES, max_bytes: MAX_IMAGE_SIZE })
      end
    end
  end
end
