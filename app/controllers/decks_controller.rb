# app/controllers/decks_controller.rb
class DecksController < ApplicationController
  before_action :authenticate_user!
  before_action :set_deck, only: [:edit, :update, :destroy, :add_card, :remove_card]

  def index
    @decks = current_user.decks
  end

  def new
    @deck = current_user.decks.new
  end

  def create
    @deck = current_user.decks.new(deck_params)
    if @deck.save
      redirect_to edit_deck_path(@deck), notice: "デッキを作成しました"
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @my_cards = current_user.cards
    @deck_card_ids = @deck.card_ids
  end

  def update
    if @deck.update(deck_params)
      redirect_to decks_path, notice: "デッキ名を更新しました"
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @deck.destroy
    redirect_to decks_path, notice: "デッキを削除しました"
  end

  def add_card
    card = current_user.cards.find(params[:card_id])

    if (error = @deck.add_card(card))
      redirect_to edit_deck_path(@deck), alert: Deck::ADD_CARD_ERRORS.fetch(error) and return
    end

    redirect_to edit_deck_path(@deck), notice: "#{card.name}を追加しました"
  end

  def remove_card
    card = current_user.cards.find(params[:card_id])
    @deck.cards.delete(card)
    redirect_to edit_deck_path(@deck)
  end

  private

  def set_deck
    @deck = current_user.decks.find(params[:id])
  end

  def deck_params
    params.require(:deck).permit(:name)
  end
end