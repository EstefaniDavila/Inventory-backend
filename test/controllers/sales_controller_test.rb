require "test_helper"

class Api::V1::SalesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @token = JsonWebToken.encode(user_id: @user.id)
    @headers = { "Authorization" => "Bearer #{@token}" }

    @category = Category.first || Category.create!(name: "Categoría POS")
    @product = Product.create!(
      name: "Propóleo Jarabe",
      internal_code: "PRD-PROP-01",
      category: @category,
      base_unit: "frasco",
      public_price: 25.0,
      cost: 12.0,
      active: true
    )

    InventoryMovement.create!(
      product: @product,
      movement_type: "adjustment_in",
      quantity: 50.0,
      unit_cost: 12.0,
      notes: "Stock test",
      user: @user
    )
  end

  test "POST /api/v1/sales creates sale successfully and returns 201" do
    post "/api/v1/sales", headers: @headers, params: {
      sale: {
        customer_name: "María Gómez",
        document_type: "boleta",
        items: [
          {
            product_id: @product.id,
            quantity: 2,
            unit_price: 25.0
          }
        ],
        payments: [
          {
            payment_method: "cash",
            amount: 50.0,
            amount_tendered: 60.0,
            change_amount: 10.0
          }
        ]
      }
    }, as: :json

    assert_response :created
    json = JSON.parse(response.body)
    assert_equal "María Gómez", json["sale"]["customer_name"]
    assert_equal 50.0, json["sale"]["total"]
    assert_equal 1, json["sale"]["items"].length
    assert_equal 1, json["sale"]["payments"].length
  end

  test "GET /api/v1/sales lists sales" do
    get "/api/v1/sales", headers: @headers
    assert_response :success
    json = JSON.parse(response.body)
    assert json.key?("sales")
    assert json.key?("pagination")
  end
end
