Rails.application.routes.draw do
  namespace :api do
    namespace :v1 do
      get "health", to: "health#index"
      get "business_setting", to: "business_settings#show"

      post "auth/login", to: "auth#login"
      get "auth/me", to: "auth#me"
      delete "auth/logout", to: "auth#logout"

      # Fase 2: Catálogo
      resources :categories
      resources :brands
      get "products/barcode/:barcode", to: "products#barcode"
      resources :products

      # Fase 3: Proveedores, Compras, Lotes e Inventario
      resources :companies

      resources :purchases do
        member do
          post :confirm
          post :cancel
        end
      end

      resources :expenses, only: [ :index, :create, :destroy ]

      get "inventory", to: "inventory#index"
      get "inventory/low_stock", to: "inventory#low_stock"
      get "inventory/expired", to: "inventory#expired"
      get "inventory/expiring", to: "inventory#expiring"
      get "inventory/batches", to: "inventory#batches"
      get "inventory/movements", to: "inventory#movements"
      post "inventory/adjustments", to: "inventory#adjustments"

      # Consulta DNI Reniec
      get "dni/:dni", to: "dnis#show"

      # Fase 4: Caja / POS
      get "cash_shifts/current", to: "cash_shifts#current"
      post "cash_shifts/open", to: "cash_shifts#open"
      post "cash_shifts/close", to: "cash_shifts#close"
      resources :cash_shifts, only: [:index]

      resources :sales, only: [:index, :show, :create] do
        member do
          post :cancel
        end
      end
    end
  end

  get "up" => "rails/health#show", as: :rails_health_check
  root to: "api/v1/health#index"
end
