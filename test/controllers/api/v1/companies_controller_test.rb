require "test_helper"

class Api::V1::CompaniesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @token = JsonWebToken.encode(user_id: @user.id)
    @headers = { "Authorization" => "Bearer #{@token}" }
    @company = companies(:one)
  end

  test "GET /api/v1/companies requiere autenticación" do
    get api_v1_companies_url, as: :json
    assert_response :unauthorized
  end

  test "GET /api/v1/companies lista proveedores y permite buscar" do
    get api_v1_companies_url, headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert json["companies"].is_a?(Array)
    assert json["companies"].any? { |c| c["ruc"] == @company.ruc }

    get api_v1_companies_url(search: "Tiens"), headers: @headers, as: :json
    assert_response :success
    json_search = JSON.parse(response.body)
    assert_equal 1, json_search["companies"].length
  end

  test "POST /api/v1/companies crea nuevo proveedor" do
    assert_difference("Company.count", 1) do
      post api_v1_companies_url,
           params: {
             company: {
               ruc: "20888999111",
               business_name: "BioNaturistas S.A.C.",
               trade_name: "BioNatur",
               contact_name: "Carlos Rivera",
               phone: "998877665",
               email: "ventas@bionatur.com",
               address: "Av. Las Flores 456",
               is_supplier: true
             }
           },
           headers: @headers,
           as: :json
    end
    assert_response :created
    json = JSON.parse(response.body)
    assert_equal "BioNaturistas S.A.C.", json["company"]["business_name"]
  end

  test "PATCH /api/v1/companies/:id actualiza proveedor" do
    patch api_v1_company_url(@company),
          params: { company: { contact_name: "Juan Perez Modificado" } },
          headers: @headers,
          as: :json
    assert_response :success
    assert_equal "Juan Perez Modificado", @company.reload.contact_name
  end

  test "DELETE /api/v1/companies/:id realiza soft delete desactivando" do
    delete api_v1_company_url(@company), headers: @headers, as: :json
    assert_response :success
    assert_not @company.reload.active
  end
end
