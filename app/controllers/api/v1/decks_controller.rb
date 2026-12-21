module Api
  module V1
    class DecksController < BaseController
      before_action :set_deck, only: [:show, :update, :destroy, :add_card, :remove_card]

      def index
        decks = current_user.decks.order(:id)
        render json: { decks: decks.map { |d| deck_json(d) } }
      end

      def show
        render json: { deck: deck_json(@deck, with_cards: true) }
      end

      def create
        deck = current_user.decks.new(deck_params)
        return render_validation_errors(deck) unless deck.save

        render json: { deck: deck_json(deck, with_cards: true) }, status: :created
      end

      def update
        return render_validation_errors(@deck) unless @deck.update(deck_params)

        render json: { deck: deck_json(@deck, with_cards: true) }
      end

      def destroy
        @deck.destroy
        head :no_content
      end

      # POST /api/v1/decks/:id/cards/:card_id （ルールは Web と同じ Deck#add_card）
      def add_card
        card = current_user.cards.find(params[:card_id])
        if (error = @deck.add_card(card))
          raise Error.new(422, error.to_s, Deck::ADD_CARD_ERRORS.fetch(error))
        end

        render json: { deck: deck_json(@deck.reload, with_cards: true) }
      end

      # DELETE /api/v1/decks/:id/cards/:card_id
      def remove_card
        card = current_user.cards.find(params[:card_id])
        @deck.cards.delete(card)
        render json: { deck: deck_json(@deck.reload, with_cards: true) }
      end

      private

      def set_deck
        @deck = current_user.decks.find(params[:id])
      end

      def deck_params
        params.require(:deck).permit(:name)
      end
    end
  end
end
