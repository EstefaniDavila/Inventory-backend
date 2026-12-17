class ApplicationController < ActionController::API
  before_action :authenticate_request

  attr_reader :current_user

  private

  def authenticate_request
    header = request.headers["Authorization"]
    token = header.split(" ").last if header.present?

    if token.present?
      decoded = JsonWebToken.decode(token)
      if decoded && (@current_user = User.find_by(id: decoded[:user_id]))
        return
      end
    end

    render json: { error: "No autorizado. Token inválido o ausente." }, status: :unauthorized
  end
end