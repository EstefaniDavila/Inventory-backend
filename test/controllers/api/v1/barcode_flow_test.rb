require "test_helper"

class Api::V1::BarcodeFlowTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @token = JsonWebToken.encode(user_id: @user.id)
    @headers = { "Authorization" => "Bearer #{@token}" }
    @category = categories(:vitaminas)
    @brand = brands(:tiens)
  end

  test "1 y 2: Registrar producto nuevo con código de barras y generar código interno automático" do
    assert_difference("Product.count", 1) do
      post api_v1_products_url,
           params: {
             product: {
               name: "Hierro Gomitas Test",
               category_id: @category.id,
               brand_id: @brand.id,
               base_unit: "gomita",
               public_price: 35.0,
               cost: 22.0,
               minimum_stock: 5,
               tracks_expiration: true,
               allows_fractional_sale: true,
               product_barcodes_attributes: [
                 { barcode: "7751234567890", barcode_type: "EAN-13", is_primary: true }
               ],
               product_presentations_attributes: [
                 { name: "Unidad", quantity_in_base_units: 1, price: 35.0, cost: 22.0, can_be_sold: true }
               ]
             }
           },
           headers: @headers,
           as: :json
    end

    assert_response :created
    json = JSON.parse(response.body)
    product = Product.find(json["product"]["id"])

    # Verifica código interno automático PRD-XXXXXX
    assert_match(/^PRD-\d{6}$/, product.internal_code)
    # Verifica código de barras asociado
    assert_equal 1, product.product_barcodes.count
    assert_equal "7751234567890", product.product_barcodes.first.barcode

    # Punto 14 y 15: Registrar producto NO genera stock inicial (stock = 0)
    assert_equal 0.0, product.current_stock
    assert_equal 0, product.inventory_movements.count
  end

  test "3: Detectar código existente mediante endpoint barcode" do
    p = products(:one)
    barcode = product_barcodes(:barcode_one).barcode

    get "/api/v1/products/barcode/#{barcode}", headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal p.id, json["product"]["id"]
    assert_equal "product", json["barcode_source"]
    assert_equal barcode, json["matched_barcode"]
  end

  test "4: Impedir duplicación de código de barras entre productos y presentaciones" do
    # Código ya usado en producto :one (DEV-BAR-001)
    existing_code = product_barcodes(:barcode_one).barcode

    # Intentar crear un nuevo producto con el mismo código de barras
    post api_v1_products_url,
         params: {
           product: {
             name: "Hierro Gomitas Premium Duplicado",
             category_id: @category.id,
             base_unit: "gomita",
             public_price: 40.0,
             cost: 25.0,
             product_barcodes_attributes: [
               { barcode: existing_code, barcode_type: "EAN-13", is_primary: true }
             ]
           }
         },
         headers: @headers,
         as: :json

    assert_response :unprocessable_entity
    json = JSON.parse(response.body)
    assert json["errors"].to_s.include?("ya está asociado") || json["errors"].to_s.include?("ya está en uso")

    # Intentar usar el código en una presentación de otro producto
    post api_v1_products_url,
         params: {
           product: {
             name: "Hierro Gomitas Presentación Duplicada",
             category_id: @category.id,
             base_unit: "gomita",
             public_price: 40.0,
             cost: 25.0,
             product_presentations_attributes: [
               { name: "Caja Especial", quantity_in_base_units: 10, price: 100.0, barcode: existing_code }
             ]
           }
         },
         headers: @headers,
         as: :json

    assert_response :unprocessable_entity
  end

  test "7: Escaneo de código de presentación detecta presentación y factor" do
    pres = product_presentations(:pres_caja) # Caja x 30
    get "/api/v1/products/barcode/#{pres.barcode}", headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal "presentation", json["barcode_source"]
    assert_equal pres.id, json["matched_presentation"]["id"]
    assert_equal 30.0, json["matched_presentation"]["quantity_in_base_units"]
  end

  test "8, 9, 10, 11: Compra con conversión de 10 cajas x 30 = +300 unidades base y soporte de múltiples lotes con el mismo código" do
    supplier = companies(:one)
    product = products(:one)
    pres_caja = product_presentations(:pres_caja)

    # Compra Lote A: 10 cajas x 30 = 300 unidades base
    purchase1 = Purchase.create!(
      company: supplier,
      user: @user,
      document_type: "factura",
      series: "F001",
      number: "000701",
      purchase_date: Date.current,
      status: "draft"
    )
    purchase1.purchase_items.create!(
      product: product,
      product_presentation: pres_caja,
      quantity: 10,
      unit_cost: 60.0,
      batch_number: "LOTE-A-2026",
      expiration_date: Date.current + 365.days
    )
    purchase1.confirm!(@user)

    assert_equal 300.0, product.reload.current_stock
    batch_a = ProductBatch.find_by!(product: product, batch_number: "LOTE-A-2026")
    assert_equal 300.0, batch_a.quantity

    # Compra Lote B del MISMO producto y MISMO código de barras: 5 cajas x 30 = 150 unidades base
    purchase2 = Purchase.create!(
      company: supplier,
      user: @user,
      document_type: "factura",
      series: "F001",
      number: "000702",
      purchase_date: Date.current,
      status: "draft"
    )
    purchase2.purchase_items.create!(
      product: product,
      product_presentation: pres_caja,
      quantity: 5,
      unit_cost: 60.0,
      batch_number: "LOTE-B-2028",
      expiration_date: Date.current + 700.days
    )
    purchase2.confirm!(@user)

    # Total de inventario = 300 + 150 = 450
    assert_equal 450.0, product.reload.current_stock

    # Ambos lotes existen por separado para el mismo producto / código
    batch_b = ProductBatch.find_by!(product: product, batch_number: "LOTE-B-2028")
    assert_equal 150.0, batch_b.quantity
    assert_equal 300.0, batch_a.reload.quantity
  end

  test "12 y 13: Producto sin código comercial genera PRD-XXXXXX sin error" do
    post api_v1_products_url,
         params: {
           product: {
             name: "Hierba Luisa Natural Granel",
             category_id: categories(:suplementos).id,
             base_unit: "gramo",
             public_price: 0.10,
             cost: 0.05,
             product_barcodes_attributes: [],
             product_presentations_attributes: [
               { name: "Bolsa 100g", quantity_in_base_units: 100, price: 10.0, cost: 5.0 }
             ]
           }
         },
         headers: @headers,
         as: :json

    assert_response :created
    json = JSON.parse(response.body)
    assert_match(/^PRD-\d{6}$/, json["product"]["internal_code"])
    assert_equal 0.0, Product.find(json["product"]["id"]).current_stock
  end
end
