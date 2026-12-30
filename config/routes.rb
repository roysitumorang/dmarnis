Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  scope "account", controller: "accounts", as: "account" do
    get "login", action: :new
    post "login", action: :create
    delete "logout", action: :destroy
    resource :password, only: %i[new create edit update], controller: "passwords"
  end

  namespace :admin do
    root "overview#index"
    get "overview.xml", to: "overview#feed", as: :overview_feed, format: false, defaults: { format: "xml" }
    resources :events, only: :destroy

    resources :articles do
      member { get :preview }
      resources :comments, only: %i[index create edit update]
      resource :asset_assignments, only: %i[create update destroy]
    end
    resources :trash, only: %i[index update destroy], controller: "trash"
    resources :autosaves, only: %i[update destroy]
    resources :comments, only: %i[index destroy] do
      member do
        post :approve
        post :unapprove
      end
      collection { delete :purge }
    end
    resources :sections, except: %i[new show] do
      collection { post :order }
      member { post :order_articles }
    end
    resources :assets, except: :show
    resources :users, except: :show do
      member do
        post :enable
        post :toggle_admin
      end
    end
    resources :sites, except: :show
    resources :redirects, only: %i[index create destroy]
    resource :settings, only: %i[edit update]

    resources :themes, only: %i[index create destroy], constraints: { id: /[^\/]+/ } do
      member do
        get :export
        get :preview
        post :activate
      end
      resources :files, only: %i[index create edit update destroy], controller: "theme_files", constraints: { theme_id: /[^\/]+/, id: /[^\/]+/ }, format: false
    end
  end

  # Theme files keep the short URLs templates expect.
  get ":directory/:filename", to: "theme_files#show", format: false, as: :theme_file,
      constraints: { directory: /stylesheets|javascripts|images/, filename: /[^\/]+/ }

  get "sitemap.xml", to: "seo#sitemap", format: false, as: :sitemap
  get "robots.txt", to: "seo#robots", format: false
  get "feed/*path", to: "feeds#show", format: false, as: :feed

  # Everything else belongs to the site's sections and articles. Active Storage
  # adds its /rails routes after these, so they have to be let through.
  constraints(->(request) { !request.path.start_with?("/rails/") }) do
    get "*path", to: "public#show", format: false, as: :dispatch
    post "*path", to: "comments#create", format: false
  end
  root "public#show"
end
