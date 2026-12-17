module Api
  module V1
    class BusinessSettingsController < ApplicationController
      skip_before_action :authenticate_request, only: [:show]

      def show
        setting = BusinessSetting.current
        render json: {
          business_setting: {
            nombre_comercial: setting.nombre_comercial,
            razon_social: setting.razon_social,
            ruc: setting.ruc,
            direccion: setting.direccion,
            telefono: setting.telefono,
            correo: setting.correo,
            logo: setting.logo,
            mensaje_ticket: setting.mensaje_ticket
          }
        }, status: :ok
      end
    end
  end
end