require "test_helper"
require "minitest/mock"

class Api::V1::DnisControllerTest < ActionDispatch::IntegrationTest
  def setup
    @original_token = ENV["APIS_DNI_TOKEN"]
    ENV["APIS_DNI_TOKEN"] = "test_apis_token_123"
  end

  def teardown
    ENV["APIS_DNI_TOKEN"] = @original_token
  end

  test "GET /api/v1/dni/:dni with valid 8 digits returns normalized json" do
    mock_data = {
      success: true,
      data: {
        dni: "46027897",
        nombres: "CARLOS ALBERTO",
        apellido_paterno: "DAVILA",
        apellido_materno: "PEREZ",
        nombre_completo: "CARLOS ALBERTO DAVILA PEREZ"
      }
    }

    DniLookupService.stub(:call, mock_data) do
      get "/api/v1/dni/46027897"
      assert_response :success
      json = JSON.parse(response.body)
      assert json["success"]
      assert_equal "46027897", json["data"]["dni"]
      assert_equal "CARLOS ALBERTO DAVILA PEREZ", json["data"]["nombre_completo"]
    end
  end

  test "GET /api/v1/dni/:dni with invalid digits returns error message" do
    get "/api/v1/dni/123"
    assert_response :bad_request
    json = JSON.parse(response.body)
    assert_not json["success"]
    assert_equal "El DNI debe tener 8 dígitos.", json["message"]
  end

  test "GET /api/v1/dni/:dni returns not found message when DNI does not exist" do
    mock_data = {
      success: false,
      message: "No se encontró información para el DNI ingresado.",
      status: :not_found
    }

    DniLookupService.stub(:call, mock_data) do
      get "/api/v1/dni/00000000"
      assert_response :not_found
      json = JSON.parse(response.body)
      assert_not json["success"]
      assert_equal "No se encontró información para el DNI ingresado.", json["message"]
    end
  end

  test "GET /api/v1/dni/:dni returns error when token is missing" do
    ENV["APIS_DNI_TOKEN"] = nil
    get "/api/v1/dni/46027897"
    assert_response :service_unavailable
    json = JSON.parse(response.body)
    assert_not json["success"]
    assert_equal "APIS_DNI_TOKEN no está configurado.", json["message"]
  end
end
