module Api
  module V1
    class AuthController < ApplicationController
      skip_before_action :authenticate_request, only: [:login]

      def login
        email = params[:email].to_s.strip.downcase
        user = User.find_by(email: email)

        if user&.authenticate(params[:password])
          token = JsonWebToken.encode(user_id: user.id)
          render json: {
            token: token,
            user: {
              id: user.id,
              name: user.name,
              email: user.email,
              role: user.role
            },
            message: "Inicio de sesión exitoso"
          }, status: :ok
        else
          render json: { error: "Credenciales inválidas. Verifica tu correo y contraseña." }, status: :unauthorized
        end
      end

      def me
        render json: {
          user: {
            id: current_user.id,
            name: current_user.name,
            email: current_user.email,
            role: current_user.role,
            created_at: current_user.created_at
          }
        }, status: :ok
      end

      def logout
        render json: { message: "Sesión cerrada correctamente" }, status: :ok
      end
    end
  end
end