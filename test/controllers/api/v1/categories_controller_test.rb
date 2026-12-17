require "test_helper"

class Api::V1::CategoriesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @token = JsonWebToken.encode(user_id: @user.id)
    @headers = { "Authorization" => "Bearer #{@token}" }
    @category = categories(:suplementos)
  end

  test "GET /api/v1/categories lista categorías" do
    get api_v1_categories_url, headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert json["categories"].is_a?(Array)
  end

  test "POST /api/v1/categories crea categoría" do
    assert_difference("Category.count", 1) do
      post api_v1_categories_url,
           params: { category: { name: "Nueva Categoría", description: "Desc" } },
           headers: @headers,
           as: :json
    end
    assert_response :created
  end

  test "PATCH /api/v1/categories/:id actualiza categoría" do
    patch api_v1_category_url(@category),
          params: { category: { description: "Actualizada" } },
          headers: @headers,
          as: :json
    assert_response :success
    @category.reload
    assert_equal "Actualizada", @category.description
  end

  test "DELETE /api/v1/categories/:id desactiva lógicamente" do
    delete api_v1_category_url(@category), headers: @headers, as: :json
    assert_response :success
    @category.reload
    assert_not @category.active
  end
end