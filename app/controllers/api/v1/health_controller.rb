module Api
  module V1
    class HealthController < ApplicationController
      skip_before_action :authenticate_request, only: [:index]

      def index
        db_status = begin
          ActiveRecord::Base.connection.execute("SELECT 1")
          "connected"
        rescue StandardError => e
          "disconnected: #{e.message}"
        end

        render json: {
          status: "ok",
          service: "Inventory Backend API (Rails 7)",
          version: "2026.12.19-paginated",
          postgres: db_status,
          timestamp: Time.current
        }, status: :ok
      end
    end
  end
end