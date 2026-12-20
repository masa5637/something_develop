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

  resources :games, only: [:show, :create, :destroy] do
    collection do
      post :create_room
      post :join_room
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
end
