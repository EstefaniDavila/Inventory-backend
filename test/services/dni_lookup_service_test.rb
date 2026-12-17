require "test_helper"
require "minitest/mock"
require "net/http"

class DniLookupServiceTest < ActiveSupport::TestCase
  def setup
    @original_token = ENV["APIS_DNI_TOKEN"]
    ENV["APIS_DNI_TOKEN"] = "test_apis_token_123"
  end

  def teardown
    ENV["APIS_DNI_TOKEN"] = @original_token
  end

  test "returns error when DNI has less than 8 digits" do
    result = DniLookupService.call("1234567")
    assert_not result[:success]
    assert_equal "El DNI debe tener 8 dígitos.", result[:message]
  end

  test "returns error when DNI has more than 8 digits" do
    result = DniLookupService.call("123456789")
    assert_not result[:success]
    assert_equal "El DNI debe tener 8 dígitos.", result[:message]
  end

  test "returns error when DNI contains letters or symbols" do
    result = DniLookupService.call("4602789A")
    assert_not result[:success]
    assert_equal "El DNI debe tener 8 dígitos.", result[:message]

    result2 = DniLookupService.call("46-02789")
    assert_not result2[:success]
    assert_equal "El DNI debe tener 8 dígitos.", result2[:message]
  end

  test "returns error when APIS_DNI_TOKEN is not configured" do
    ENV["APIS_DNI_TOKEN"] = nil
    result = DniLookupService.call("46027897")
    assert_not result[:success]
    assert_equal "APIS_DNI_TOKEN no está configurado.", result[:message]

    ENV["APIS_DNI_TOKEN"] = ""
    result2 = DniLookupService.call("46027897")
    assert_not result2[:success]
    assert_equal "APIS_DNI_TOKEN no está configurado.", result2[:message]
  end

  test "returns success and normalized data on successful APIS.net.pe response" do
    mock_response = Net::HTTPSuccess.new("1.1", "200", "OK")
    mock_body = {
      "numeroDocumento" => "46027897",
      "nombres" => "CARLOS ALBERTO",
      "apellidoPaterno" => "DAVILA",
      "apellidoMaterno" => "PEREZ"
    }.to_json
    mock_response.instance_variable_set(:@read, true)
    mock_response.instance_variable_set(:@body, mock_body)

    service = DniLookupService.new("46027897")
    service.stub(:execute_http_request, mock_response) do
      result = service.lookup
      assert result[:success]
      assert_equal "46027897", result[:data][:dni]
      assert_equal "CARLOS ALBERTO", result[:data][:nombres]
      assert_equal "DAVILA", result[:data][:apellido_paterno]
      assert_equal "PEREZ", result[:data][:apellido_materno]
      assert_equal "CARLOS ALBERTO DAVILA PEREZ", result[:data][:nombre_completo]
    end
  end

  test "returns error when DNI is not found (404 / 422)" do
    mock_response = Net::HTTPNotFound.new("1.1", "404", "Not Found")
    mock_response.instance_variable_set(:@read, true)
    mock_response.instance_variable_set(:@body, { "message" => "Not found" }.to_json)

    service = DniLookupService.new("00000000")
    service.stub(:execute_http_request, mock_response) do
      result = service.lookup
      assert_not result[:success]
      assert_equal "No se encontró información para el DNI ingresado.", result[:message]
    end
  end

  test "handles external service timeout or network error gracefully" do
    service = DniLookupService.new("46027897")
    raise_timeout = ->(*_args) { raise Net::OpenTimeout.new("execution expired") }

    service.stub(:execute_http_request, raise_timeout) do
      result = service.lookup
      assert_not result[:success]
      assert_equal "No se pudo consultar el DNI en este momento.", result[:message]
    end
  end
end
