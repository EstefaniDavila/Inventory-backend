require "test_helper"

class Api::V1::InventoryControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @token = JsonWebToken.encode(user_id: @user.id)
    @headers = { "Authorization" => "Bearer #{@token}" }
    @product = products(:one) # minimum_stock: 10
  end

  test "GET /api/v1/inventory devuelve inventario general y estados" do
    InventoryMovement.create!(
      product: @product,
      movement_type: "purchase_entry",
      quantity: 100,
      unit_cost: 2.0,
      user: @user
    )

    get api_v1_inventory_url, headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert json["inventory"].is_a?(Array)
    prod_inv = json["inventory"].find { |i| i["id"] == @product.id }
    assert_not_nil prod_inv
    assert_equal 100.0, prod_inv["current_stock"]
    assert_equal "normal", prod_inv["stock_status"]
  end

  test "GET /api/v1/inventory/low_stock lista productos con stock menor o igual al mínimo" do
    get api_v1_inventory_low_stock_url, headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert json["low_stock"].any? { |i| i["id"] == @product.id }
  end

  test "GET /api/v1/inventory/expired y /expiring devuelven lotes correctamente" do
    ProductBatch.create!(
      product: @product,
      batch_number: "LOT-EXP-1",
      quantity: 50,
      cost_per_base_unit: 1.5,
      expiration_date: Date.current - 10.days
    )
    ProductBatch.create!(
      product: @product,
      batch_number: "LOT-SOON-1",
      quantity: 40,
      cost_per_base_unit: 1.5,
      expiration_date: Date.current + 10.days
    )

    get api_v1_inventory_expired_url, headers: @headers, as: :json
    assert_response :success
    json_exp = JSON.parse(response.body)
    assert json_exp["expired_batches"].any? { |b| b["batch_number"] == "LOT-EXP-1" }

    get api_v1_inventory_expiring_url(days: 30), headers: @headers, as: :json
    assert_response :success
    json_soon = JSON.parse(response.body)
    assert json_soon["expiring_batches"].any? { |b| b["batch_number"] == "LOT-SOON-1" }
  end

  test "GET /api/v1/inventory/movements devuelve el Kardex con saldo acumulado" do
    InventoryMovement.create!(
      product: @product,
      movement_type: "purchase_entry",
      quantity: 50,
      unit_cost: 2.0,
      user: @user
    )
    InventoryMovement.create!(
      product: @product,
      movement_type: "adjustment_out",
      quantity: 10,
      unit_cost: 2.0,
      user: @user,
      notes: "Merma de prueba"
    )

    get api_v1_inventory_movements_url(product_id: @product.id), headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    movements = json["movements"]
    assert_equal 2, movements.length
    assert_equal 40.0, movements.first["balance"]
  end

  test "POST /api/v1/inventory/adjustments registra ajuste con motivo obligatorio" do
    post api_v1_inventory_adjustments_url,
         params: {
           product_id: @product.id,
           movement_type: "adjustment_in",
           quantity: 20
         },
         headers: @headers,
         as: :json
    assert_response :unprocessable_entity

    assert_difference("InventoryMovement.count", 1) do
      post api_v1_inventory_adjustments_url,
           params: {
             product_id: @product.id,
             movement_type: "adjustment_in",
             quantity: 20,
             notes: "Conteo físico inicial"
           },
           headers: @headers,
           as: :json
    end
    assert_response :created
    assert_equal 20.0, @product.reload.current_stock
  end

  test "POST /api/v1/inventory/adjustments no permite salida mayor al stock disponible" do
    post api_v1_inventory_adjustments_url,
         params: {
           product_id: @product.id,
           movement_type: "adjustment_out",
           quantity: 500,
           notes: "Merma excesiva"
         },
         headers: @headers,
         as: :json
    assert_response :unprocessable_entity
    json = JSON.parse(response.body)
    assert_includes json["error"], "Stock insuficiente"
  end

  test "POST /api/v1/inventory/adjustments crea lote y vencimiento opcional en entrada" do
    exp_date = (Date.current + 90.days).to_s
    assert_difference([ "ProductBatch.count", "InventoryMovement.count" ], 1) do
      post api_v1_inventory_adjustments_url,
           params: {
             product_id: @product.id,
             movement_type: "adjustment_in",
             quantity: 8,
             batch_number: "LOTE-INI-01",
             expiration_date: exp_date,
             notes: "Ingreso con vencimiento"
           },
           headers: @headers,
           as: :json
    end
    assert_response :created
    batch = @product.product_batches.find_by!(batch_number: "LOTE-INI-01")
    assert_equal 8.0, batch.quantity.to_f
    assert_equal Date.parse(exp_date), batch.expiration_date
  end

  test "GET /api/v1/inventory, batches y movements soportan paginación y cálculo exacto de saldo" do
    InventoryMovement.create!(product: @product, movement_type: "adjustment_in", quantity: 25, unit_cost: 1.0, user: @user, notes: "Entrada prueba paginación")
    InventoryMovement.create!(product: @product, movement_type: "sale", quantity: 5, unit_cost: 1.0, user: @user, notes: "Salida prueba paginación")

    get api_v1_inventory_url(page: 1, per_page: 10), headers: @headers, as: :json
    assert_response :success
    inv_json = JSON.parse(response.body)
    assert inv_json["pagination"].present?
    assert_equal 1, inv_json["pagination"]["current_page"]

    get api_v1_inventory_movements_url(page: 1, per_page: 1, search: "Salida prueba"), headers: @headers, as: :json
    assert_response :success, response.body
    mov_json = JSON.parse(response.body)
    assert_equal 1, mov_json["movements"].length
    assert_equal 20.0, mov_json["movements"].first["balance"]
    assert_equal 1, mov_json["pagination"]["total_count"]

    get api_v1_inventory_batches_url(page: 1, per_page: 10), headers: @headers, as: :json
    assert_response :success, response.body
    bat_json = JSON.parse(response.body)
    assert bat_json["pagination"].present?
  end
end
