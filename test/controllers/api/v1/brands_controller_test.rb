require "test_helper"

class Api::V1::BrandsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @token = JsonWebToken.encode(user_id: @user.id)
    @headers = { "Authorization" => "Bearer #{@token}" }
    @brand = brands(:tiens)
  end

  test "GET /api/v1/brands lista marcas" do
    get api_v1_brands_url, headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert json["brands"].is_a?(Array)
  end

  test "POST /api/v1/brands crea marca" do
    assert_difference("Brand.count", 1) do
      post api_v1_brands_url,
           params: { brand: { name: "Nueva Marca", description: "Desc" } },
           headers: @headers,
           as: :json
    end
    assert_response :created
  end

  test "DELETE /api/v1/brands/:id desactiva marca" do
    delete api_v1_brand_url(@brand), headers: @headers, as: :json
    assert_response :success
    @brand.reload
    assert_not @brand.active
  end
end