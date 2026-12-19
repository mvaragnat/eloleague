# frozen_string_literal: true

Rails.application.routes.draw do
  # Restrict Avo to authenticated admins only
  authenticate :admin do
    mount_avo
  end

  namespace :api do
    get 'championships/:game_system_id/year/:year', to: 'championships#rankings', as: :championships_rankings
    get 'tournaments/:game_system_id/finished', to: 'tournaments#finished', as: :tournaments_finished
    get 'tournaments/:game_system_id/open', to: 'tournaments#open', as: :tournaments_open
  end
  scope '(:locale)', locale: /en|fr/ do
    devise_for :users, controllers: { sessions: 'users/sessions' }
    devise_for :admins, skip: %i[registrations passwords], controllers: { sessions: 'devise/sessions' }
    root to: 'pages#home'

    # Devise handles sessions/registrations/passwords

    # Championship
    resources :championships, only: %i[index]

    # Dashboard
    resource :dashboard, only: :show

    # Stats (accessible to authenticated users via ApplicationController)
    get 'stats', to: 'stats#index', as: :stats
    get 'stats/factions', to: 'stats#factions', as: :stats_factions
    get 'stats/players_ranking', to: 'stats#players_ranking', as: :stats_players_ranking
    get 'stats/faction_vs', to: 'stats#faction_vs', as: :stats_faction_vs
    get 'stats/faction_rating_series', to: 'stats#faction_rating_series', as: :stats_faction_rating_series
    get 'stats/faction_top_players', to: 'stats#faction_top_players', as: :stats_faction_top_players
    get 'stats/faction_games', to: 'stats#faction_games', as: :stats_faction_games

    # Game events and factions
    namespace :game do
      resources :events, only: %i[new create show]
      resources :factions, only: %i[index]
      resources :scoring_systems, only: %i[index show]
    end

    # Users search (used by player search UI) and public profile
    get 'users/search', to: 'users#search', as: :users_search
    resources :users, only: %i[show]

    # Affiliations search (used by the registration affiliation autocomplete)
    get 'affiliations/search', to: 'affiliations#search', as: :affiliations_search

    # Contact
    resources :contacts, only: %i[new create]

    # Tournaments
    resources :tournaments do
      member do
        post :register
        delete :unregister
        post :check_in
        post :open_registration
        post :lock_registration
        post :next_round
        delete :destroy_last_round
        post :finalize
        post :email_players
        post :export_members
      end

      namespace :tournament do
        resources :rounds, only: %i[index show]
        resources :matches, only: %i[index show update new create] do
          member do
            patch :reassign
          end
        end
        resources :registrations, only: %i[show update]
      end
    end
  end
end
