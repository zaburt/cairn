Rails.application.routes.draw do
  resource :session
  resource :password, only: %i[ edit update ]
  resources :users, except: :destroy do
    resources :dues_entries, only: %i[ create destroy ]
    member do
      get :avatar, to: 'avatars#show'
      post :reset_password
      post :deactivate
      post :activate
    end
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get 'up' => 'rails/health#show', as: :rails_health_check

  resources :events do
    resources :participations, controller: 'event_participations', only: :create do
      collection do
        get :candidates
        post :person
        patch :bulk
      end
    end
  end
  resources :participations, controller: 'event_participations', only: :update do
    member do
      post :cancel
      patch :stop
    end
  end
  resources :reports, only: :index do
    collection do
      get :members
      get :events
      get :dues
    end
  end
  get 'my_events', to: 'my_events#index'
  resource :notifications, only: %i[show update] do
    post :send_test
  end
  resources :push_subscriptions, only: %i[create destroy]
  resources :notification_settings, only: %i[index show update] do
    member do
      post :send_test
      delete 'devices/:device_id', action: :destroy_device, as: :device
    end
  end
  resources :broadcasts, only: %i[index new create] do
    patch :cancel, on: :member
  end
  resources :event_types, except: :show
  resources :dues_rates, except: :show
  resources :labels, except: :show
  resources :stops, except: :show
  resources :imports, only: %i[new create] do
    get :template, on: :collection
  end

  root 'events#index'

  # Installable app: manifest and service worker are rendered from app/views/pwa/*
  get 'manifest' => 'rails/pwa#manifest', as: :pwa_manifest, defaults: { format: :json }
  get 'service-worker' => 'rails/pwa#service_worker', as: :pwa_service_worker, defaults: { format: :js }

  # Defines the root path route ("/")
  # root "posts#index"
end
