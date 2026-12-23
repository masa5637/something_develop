Rails.application.routes.draw do
  get 'cards/index'
  get 'cards/new'
  get 'cards/create'
  get 'cards/edit'
  get 'cards/update'
  get 'cards/destroy'
  devise_for :users
  get 'home/index'
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Defines the root path route ("/")
  # root "posts#index"
  root "home#index"

  get  '/login',  to: 'sessions#new'
  post '/login',  to: 'sessions#create'

  resources :battle, only: [:show]

  resources :lobby, only: [:index]

  resources :cards do
    member do
      post :duplicate
    end
  end

  resources :decks do
    member do
      post "add_card/:card_id", action: :add_card, as: :add_card
      delete "remove_card/:card_id", action: :remove_card, as: :remove_card
    end
  end

  # 管理画面（users.admin = true の人だけ。それ以外は 404）
  namespace :admin do
    root "dashboard#index"
    resources :users, only: [:index, :show, :destroy] do
      member { patch :toggle_admin }
    end
    resources :cards, only: [:index, :destroy]
    resources :games, only: [:index, :destroy]
  end

  resources :games, only: [:show, :create, :destroy] do
    collection do
      post :create_room
      post :join_room
      post :random_match
    end
    member do
      get  :poll
      post :surrender
      post :play_card
      post :attack
      post :end_turn
      post :cpu_step
      post :select_spell
      post :confirm_spell_target
      post :cancel_spell
      post :select_attacker
      post :confirm_attack_target
      post :cancel_attack
    end
  end
  # ---- iOS アプリ用 JSON API（既存の Web のルートは変えずに追加） ----
  namespace :api, defaults: { format: :json } do
    namespace :v1 do
      post   "auth/sign_up",  to: "auth#sign_up"
      post   "auth/sign_in",  to: "auth#sign_in"
      delete "auth/sign_out", to: "auth#sign_out"

      get    "me", to: "me#show"
      delete "me", to: "me#destroy"

      get "rules", to: "rules#show"

      resources :cards, only: [:index, :show, :create, :update, :destroy] do
        member do
          post :duplicate
        end
      end

      resources :decks, only: [:index, :show, :create, :update, :destroy] do
        member do
          post   "cards/:card_id", action: :add_card,    as: :add_card
          delete "cards/:card_id", action: :remove_card, as: :remove_card
        end
      end

      # /games/:id より前に定義する（current や rooms が id として扱われないように）
      get  "games/current",    to: "games#current"
      post "games/rooms",      to: "games#create_room"
      post "games/rooms/join", to: "games#join_room"
      post "games/rooms/random", to: "games#random_match"

      resources :games, only: [:index, :show, :create, :destroy] do
        member do
          get  :poll
          post :play_card
          post :select_spell
          post :confirm_spell_target
          post :cancel_spell
          post :select_attacker
          post :confirm_attack_target
          post :cancel_attack
          post :attack
          post :end_turn
          post :cpu_step
          post :surrender
        end
      end
    end
  end
end
