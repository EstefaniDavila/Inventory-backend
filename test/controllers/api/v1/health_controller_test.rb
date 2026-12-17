require "test_helper"

class Api::V1::HealthControllerTest < ActionDispatch::IntegrationTest
  test "health check retorna status ok y postgres conectado" do
    get api_v1_health_url, as: :json
    assert_response :success

    json = JSON.parse(response.body)
    assert_equal "ok", json["status"]
    assert_equal "connected", json["postgres"]
  end
end