require "test_helper"

class Api::V1::ProductsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = users(:one)
    @token = JsonWebToken.encode(user_id: @user.id)
    @headers = { "Authorization" => "Bearer #{@token}" }
    @product = products(:one)
  end

  test "GET /api/v1/products lista productos con presentaciones y códigos" do
    get api_v1_products_url, headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert json["products"].is_a?(Array)
    first_p = json["products"].first
    assert first_p.key?("presentations")
    assert first_p.key?("barcodes")
    assert first_p.key?("internal_code")
  end

  test "POST /api/v1/products crea producto con presentaciones y códigos anidados" do
    assert_difference("Product.count", 1) do
      post api_v1_products_url,
           params: {
             product: {
               name: "Spirulina Pura",
               category_id: categories(:suplementos).id,
               brand_id: brands(:tiens).id,
               base_unit: "tableta",
               public_price: 2.0,
               cost: 1.0,
               minimum_stock: 15,
               tracks_expiration: true,
               allows_fractional_sale: true,
               product_barcodes_attributes: [
                 { barcode: "SPIRU-BAR-999", barcode_type: "EAN-13", is_primary: true }
               ],
               product_presentations_attributes: [
                 { name: "Unidad", quantity_in_base_units: 1, price: 2.0, cost: 1.0 },
                 { name: "Frasco x 100", quantity_in_base_units: 100, price: 180.0, cost: 90.0, barcode: "SPIRU-PRES-100" }
               ]
             }
           },
           headers: @headers,
           as: :json
    end
    assert_response :created
    json = JSON.parse(response.body)
    assert_match(/^PRD-\d{6}$/, json["product"]["internal_code"])
    assert_equal 2, json["product"]["presentations"].count
    assert_equal 1, json["product"]["barcodes"].count
  end

  test "GET /api/v1/products/barcode/:barcode busca por código de barras de producto" do
    barcode = product_barcodes(:barcode_one).barcode
    get "/api/v1/products/barcode/#{barcode}", headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @product.id, json["product"]["id"]
    assert_equal "product", json["barcode_source"]
  end

  test "GET /api/v1/products/barcode/:barcode busca por código de barras de presentación" do
    barcode = product_presentations(:pres_caja).barcode
    get "/api/v1/products/barcode/#{barcode}", headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @product.id, json["product"]["id"]
    assert_equal "presentation", json["barcode_source"]
    assert_equal "Caja x 30", json["matched_presentation"]["name"]
  end

  test "GET /api/v1/products?search= busca por texto, código interno o código de barras" do
    get api_v1_products_url(search: @product.internal_code), headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert json["products"].any? { |p| p["id"] == @product.id }
  end

  test "DELETE /api/v1/products/:id desactiva lógicamente el producto" do
    delete api_v1_product_url(@product), headers: @headers, as: :json
    assert_response :success
    @product.reload
    assert_not @product.active
  end

  test "POST /api/v1/products crea producto con stock inicial y vencimiento opcional" do
    exp_date = (Date.current + 180.days).to_s
    assert_difference([ "Product.count", "ProductBatch.count", "InventoryMovement.count" ], 1) do
      post api_v1_products_url,
           params: {
             product: {
               name: "Tocolecic",
               category_id: categories(:suplementos).id,
               brand_id: brands(:tiens).id,
               base_unit: "unidad",
               public_price: 175.0,
               cost: 133.0,
               initial_stock: 12,
               expiration_date: exp_date
             }
           },
           headers: @headers,
           as: :json
    end
    assert_response :created
    json = JSON.parse(response.body)
    assert_equal 12.0, json["product"]["current_stock"]
    assert json["product"]["tracks_expiration"]

    created = Product.find(json["product"]["id"])
    assert_equal 12.0, created.product_batches.first.quantity.to_f
    assert_equal Date.parse(exp_date), created.product_batches.first.expiration_date
  end

  test "PATCH /api/v1/products/:id convierte stock al pasar de envase a unidad suelta" do
    product = Product.create!(
      name: "Producto Envase",
      category: categories(:suplementos),
      base_unit: "frasco",
      public_price: 175.0,
      cost: 83.0
    )
    InventoryMovement.create!(
      product: product,
      movement_type: "adjustment_in",
      quantity: 15,
      unit_cost: 83.0,
      notes: "Inicial",
      user: @user
    )

    patch api_v1_product_url(product),
          params: {
            product: {
              base_unit: "cápsula",
              public_price: 6.5,
              cost: 2.77,
              convert_stock_multiplier: 30
            }
          },
          headers: @headers,
          as: :json

    assert_response :success
    json = JSON.parse(response.body)
    assert_equal 450.0, json["product"]["current_stock"]
    assert_equal "cápsula", json["product"]["base_unit"]
  end

  test "PATCH /api/v1/products/:id permite agregar stock y fecha de vencimiento al editar" do
    exp_date = (Date.current + 120.days).to_s
    patch api_v1_product_url(@product),
          params: {
            product: {
              add_stock: 5,
              expiration_date: exp_date,
              batch_number: "EDIT-LOT-1"
            }
          },
          headers: @headers,
          as: :json

    assert_response :success
    json = JSON.parse(response.body)
    assert_equal 5.0, json["product"]["current_stock"]
    assert json["product"]["tracks_expiration"]
    batch = @product.product_batches.find_by!(batch_number: "EDIT-LOT-1")
    assert_equal Date.parse(exp_date), batch.expiration_date
  end

  test "GET /api/v1/products/barcode/:barcode también encuentra por código interno" do
    get "/api/v1/products/barcode/#{@product.internal_code}", headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal @product.id, json["product"]["id"]
    assert_equal "internal_code", json["barcode_source"]
  end

  test "PATCH /api/v1/products/:id corrige el stock real con set_stock hacia arriba y hacia abajo" do
    patch api_v1_product_url(@product),
          params: { product: { set_stock: 450 } },
          headers: @headers,
          as: :json
    assert_response :success
    assert_equal 450.0, JSON.parse(response.body)["product"]["current_stock"]

    patch api_v1_product_url(@product),
          params: { product: { set_stock: 300 } },
          headers: @headers,
          as: :json
    assert_response :success
    assert_equal 300.0, JSON.parse(response.body)["product"]["current_stock"]
  end

  test "GET /api/v1/products soporta paginación de 10 en 10 y búsqueda multi-campo" do
    3.times do |i|
      Product.create!(
        name: "Producto Extra #{i}",
        category: categories(:suplementos),
        brand: brands(:tiens),
        base_unit: "cápsula",
        public_price: 10.0,
        cost: 5.0,
        minimum_stock: 1
      )
    end

    get api_v1_products_url(page: 1, per_page: 2), headers: @headers, as: :json
    assert_response :success
    json = JSON.parse(response.body)
    assert_equal 2, json["products"].length
    assert_equal 1, json["pagination"]["current_page"]
    assert_equal 2, json["pagination"]["per_page"]
    assert json["pagination"]["total_count"] >= 4
    assert json["pagination"]["total_pages"] >= 2

    # Búsqueda por nombre + marca (multi-palabra)
    get api_v1_products_url(search: "#{@product.name.split.first} #{brands(:tiens).name}", page: 1, per_page: 10), headers: @headers, as: :json
    assert_response :success
    search_json = JSON.parse(response.body)
    assert search_json["products"].any? { |p| p["id"] == @product.id }
  end
end