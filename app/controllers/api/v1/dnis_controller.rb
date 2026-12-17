module Api
  module V1
    class DnisController < ApplicationController
      skip_before_action :authenticate_request, only: [:show], raise: false

      def show
        result = DniLookupService.call(params[:dni])
        http_status = result[:success] ? :ok : (result[:status] || :unprocessable_entity)
        render json: result.except(:status), status: http_status
      end
    end
  end
end
