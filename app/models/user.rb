class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable
  has_many :cards, dependent: :destroy
  has_many :decks, dependent: :destroy
  has_many :games, dependent: :destroy
  has_many :api_tokens, dependent: :delete_all

  CPU_EMAIL = "cpu_bot@arcana.local".freeze

  def cpu_bot?
    email == CPU_EMAIL
  end

  # アカウントを削除する（API の退会で使う）。
  # この人がホストまたはゲストのゲームはすべて削除する。
  #  - games.guest_id に外部キーがあり、ゲスト側の行が残ると削除に失敗するため
  #  - 相手の対戦の state が削除されたカードを参照して Card.find が失敗するのを防ぐため
  def destroy_account!
    transaction do
      Game.where(user_id: id).or(Game.where(guest_id: id)).delete_all
      api_tokens.delete_all
      destroy!
    end
  end
end
