Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    namespace :v1 do
      # What a public address shows: GET /api/v1/page?path=/2026/1/1/hello
      get "page", to: "pages#show"
      post "comments", to: "comments#create"
      post "views", to: "views#create"
      resource :session, only: %i[show create destroy]
      resource :password, only: %i[create update]

      namespace :admin do
        get "overview", to: "overview#show"
        get "options", to: "options#show"
        resources :events, only: :destroy
        resources :articles, only: %i[index show create update destroy] do
          member { get :preview }
          resource :views, only: :show
          resources :versions, only: :show, param: :version
          resources :comments, only: :create
          resources :assets, only: %i[update destroy], controller: "asset_assignments"
        end
        resources :autosaves, only: %i[index update destroy]
        resources :history, only: :index
        resources :trash, only: %i[index update destroy], controller: "trash"
        resources :comments, only: %i[index show update destroy] do
          member do
            post :approve
            post :unapprove
          end
          collection { delete :purge }
        end
        resources :sections, only: %i[index show create update destroy] do
          collection { put :order }
          member { put :article_order }
        end
        resources :assets, only: %i[index show create update destroy]
        resources :users, only: %i[index show create update destroy] do
          member do
            post :enable
            post :toggle_admin
          end
        end
        resources :sites, only: %i[index show create update destroy]
        resources :redirects, only: %i[index create destroy]
        resource :settings, only: %i[show update]
      end
    end
  end

  scope format: false do
    get "admin/overview.xml", to: "overview#show"
    get "sitemap.xml", to: "seo#sitemap"
    get "robots.txt", to: "seo#robots"
    get "feed/*path", to: "feeds#show"
    get "*path/:feed.xml", to: "feeds#article", constraints: { feed: /comments|changes/ }
  end
end
