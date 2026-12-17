require "test_helper"

class Api::V1::BusinessSettingsControllerTest < ActionDispatch::IntegrationTest
  test "show retorna los datos de la configuración del negocio" do
    get api_v1_business_setting_url, as: :json
    assert_response :success

    json = JSON.parse(response.body)
    assert_not_nil json["business_setting"]
    assert_equal "Casa de Productos Naturales Dayan", json["business_setting"]["nombre_comercial"]
  end
end