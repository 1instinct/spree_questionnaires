Spree::Core::Engine.add_routes do
  namespace :api, defaults: { format: 'json' } do
    namespace :v2 do
      namespace :questionnaires do
        get :pending, to: 'pending#index'
        resources :answers, only: :create
      end
    end
  end
end

Spree::Core::Engine.add_routes do
  namespace :admin do
    resources :questionnaires do
      member do
        post :activate
        post :archive
      end
    end
  end
end
