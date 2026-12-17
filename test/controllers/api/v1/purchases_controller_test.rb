require "test_helper"

class Api::V1::PurchasesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @token = JsonWebToken.encode(user_id: @user.id)
    @headers = { "Authorization" => "Bearer #{@token}" }
    @company = companies(:one)
    @product = products(:one)
    @presentation = product_presentations(:pres_caja)
  end

  test "POST /api/v1/purchases crea compra en estado borrador con items" do
    assert_difference("Purchase.count", 1) do
      post api_v1_purchases_url,
           params: {
             purchase: {
               company_id: @company.id,
               document_type: "factura",
               series: "F001",
               number: "000099",
               purchase_date: Date.current.to_s,
               purchase_items_attributes: [
                 {
                   product_id: @product.id,
                   product_presentation_id: @presentation.id,
                   quantity: 4,
                   unit_cost: 50.0,
                   batch_number: "LOT-CTRL-1",
                   expiration_date: (Date.current + 365.days).to_s
                 }
               ]
             }
           },
           headers: @headers,
           as: :json
    end
    assert_response :created
    json = JSON.parse(response.body)
    assert_equal "draft", json["purchase"]["status"]
    assert_equal 200.0, json["purchase"]["total"] # 4 * 50
    assert_equal 1, json["purchase"]["purchase_items"].length
    assert_equal 120.0, json["purchase"]["purchase_items"].first["base_quantity"] # 4 * 30
  end

  test "POST /api/v1/purchases/:id/confirm confirma compra y genera kardex y lote" do
    purchase = Purchase.create!(
      company: @company,
      user: @user,
      document_type: "factura",
      series: "F001",
      number: "000100",
      purchase_date: Date.current,
      status: "draft"
    )
    purchase.purchase_items.create!(
      product: @product,
      product_presentation: @presentation,
      quantity: 5,
      unit_cost: 40.0,
      batch_number: "LOT-API-CONF",
      expiration_date: Date.current + 180.days
    )

    post confirm_api_v1_purchase_url(purchase), headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal "confirmed", json["purchase"]["status"]

    # Verifica que el stock del producto aumentó en base_quantity = 5 * 30 = 150
    assert_equal 150.0, @product.reload.current_stock
  end

  test "POST /api/v1/purchases/:id/cancel cancela compra confirmada y revierte stock" do
    purchase = Purchase.create!(
      company: @company,
      user: @user,
      document_type: "boleta",
      series: "B001",
      number: "000101",
      purchase_date: Date.current,
      status: "draft"
    )
    purchase.purchase_items.create!(
      product: @product,
      product_presentation: @presentation,
      quantity: 2,
      unit_cost: 40.0,
      batch_number: "LOT-API-CANC",
      expiration_date: Date.current + 180.days
    )
    purchase.confirm!(@user)
    assert_equal 60.0, @product.reload.current_stock

    post cancel_api_v1_purchase_url(purchase),
         params: { reason: "Error en factura proveedor" },
         headers: @headers,
         as: :json

    assert_response :success
    json = JSON.parse(response.body)
    assert_equal "cancelled", json["purchase"]["status"]
    assert_equal 0.0, @product.reload.current_stock
  end

  test "DELETE /api/v1/purchases/:id no permite borrar compra confirmada" do
    purchase = Purchase.create!(
      company: @company,
      user: @user,
      document_type: "factura",
      series: "F001",
      number: "000102",
      purchase_date: Date.current,
      status: "draft"
    )
    purchase.purchase_items.create!(
      product: @product,
      product_presentation: @presentation,
      quantity: 1,
      unit_cost: 30.0,
      batch_number: "LOT-DEL",
      expiration_date: Date.current + 90.days
    )
    purchase.confirm!(@user)

    delete api_v1_purchase_url(purchase), headers: @headers, as: :json
    assert_response :unprocessable_entity
    assert_equal "confirmed", purchase.reload.status
  end
end
