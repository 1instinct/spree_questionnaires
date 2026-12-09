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
