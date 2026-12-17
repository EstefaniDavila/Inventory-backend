# frozen_string_literal: true

require "test_helper"

class Api::V1::ProductImagesTest < ActionDispatch::IntegrationTest
  setup do
    @admin = users(:one)
    @token = JsonWebToken.encode(user_id: @admin.id)
    @auth_headers = { "Authorization" => "Bearer #{@token}" }
    @category = categories(:vitaminas) || categories(:one)
    @brand = brands(:tiens) || brands(:one)

    @sample_png_base64 = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
    @sample_jpg_base64 = "data:image/jpeg;base64,/9j/4AAQSkZJRgABAQEASABIAAD/2wBDAP//////////////////////////////////////////////////////////////////////////////////////wgALCAABAAEBAREA/8QAFBABAAAAAAAAAAAAAAAAAAAAAP/aAAgBAQABPxA="
  end

  test "1. Producto puede crearse sin imagen" do
    post api_v1_products_url,
         params: {
           product: {
             name: "Producto Sin Foto",
             category_id: @category.id,
             base_unit: "unidad",
             public_price: 25.0,
             cost: 15.0
           }
         },
         headers: @auth_headers,
         as: :json

    assert_response :created
    json = JSON.parse(response.body)
    assert_nil json["product"]["image_url"]

    product = Product.find(json["product"]["id"])
    assert_not product.image.attached?
  end

  test "2. Producto puede crearse con imagen base64" do
    post api_v1_products_url,
         params: {
           product: {
             name: "Producto Con Foto",
             category_id: @category.id,
             base_unit: "unidad",
             public_price: 30.0,
             cost: 18.0,
             image: @sample_png_base64
           }
         },
         headers: @auth_headers,
         as: :json

    assert_response :created
    json = JSON.parse(response.body)
    assert json["product"]["image_url"].present?
    assert_includes json["product"]["image_url"], "rails/active_storage/blobs"

    product = Product.find(json["product"]["id"])
    assert product.image.attached?
    assert_equal "image/png", product.image.blob.content_type
  end

  test "3. GET lista y detalle devuelven image_url cuando existe" do
    product = Product.create!(
      name: "Producto Para Test GET",
      category: @category,
      base_unit: "unidad",
      public_price: 20.0,
      cost: 10.0
    )
    product.image.attach(
      io: StringIO.new(Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==")),
      filename: "sample.png",
      content_type: "image/png"
    )

    # Detalle GET
    get api_v1_product_url(product), headers: @auth_headers
    assert_response :ok
    json = JSON.parse(response.body)
    assert json["product"]["image_url"].present?

    # Lista GET
    get api_v1_products_url, headers: @auth_headers
    assert_response :ok
    list_json = JSON.parse(response.body)
    found = list_json["products"].find { |p| p["id"] == product.id }
    assert_not_nil found
    assert found["image_url"].present?
  end

  test "4. Imagen puede reemplazarse" do
    product = Product.create!(
      name: "Producto Para Reemplazo",
      category: @category,
      base_unit: "unidad",
      public_price: 20.0,
      cost: 10.0
    )
    product.image.attach(
      io: StringIO.new("first-image"),
      filename: "first.png",
      content_type: "image/png"
    )
    old_blob_id = product.image.blob.id

    patch api_v1_product_url(product),
          params: {
            product: {
              image: @sample_jpg_base64
            }
          },
          headers: @auth_headers,
          as: :json

    assert_response :ok
    product.reload
    assert product.image.attached?
    assert_not_equal old_blob_id, product.image.blob.id
    assert_equal "image/jpeg", product.image.blob.content_type
  end

  test "5. Imagen puede eliminarse con remove_image: true" do
    product = Product.create!(
      name: "Producto Para Eliminar Foto",
      category: @category,
      base_unit: "unidad",
      public_price: 20.0,
      cost: 10.0
    )
    product.image.attach(
      io: StringIO.new("test-photo"),
      filename: "photo.png",
      content_type: "image/png"
    )
    assert product.image.attached?

    patch api_v1_product_url(product),
          params: {
            product: {
              remove_image: true
            }
          },
          headers: @auth_headers,
          as: :json

    assert_response :ok
    json = JSON.parse(response.body)
    assert_nil json["product"]["image_url"]

    product.reload
    assert_not product.image.attached?
  end

  test "6. Rechazar archivo no válido o tipo prohibido" do
    product = Product.new(
      name: "Producto Archivo Invalido",
      category: @category,
      base_unit: "unidad",
      public_price: 20.0,
      cost: 10.0
    )
    product.image.attach(
      io: StringIO.new("%PDF-1.4..."),
      filename: "document.pdf",
      content_type: "application/pdf"
    )

    assert_not product.valid?
    assert_includes product.errors[:image], "debe ser de tipo JPG, PNG o WEBP"
  end

  test "7. Modificar imagen NO modifica stock ni genera movimientos" do
    product = Product.create!(
      name: "Hierro Para Test Imagen",
      category: @category,
      base_unit: "unidad",
      public_price: 35.0,
      cost: 22.0
    )
    # Crear stock a través de movimiento legítimo
    supplier = Company.suppliers.first || companies(:one)
    purchase = Purchase.create!(
      company: supplier,
      user: @admin,
      document_type: "factura",
      series: "F001",
      number: "0001234",
      purchase_date: Date.current,
      status: "draft"
    )
    pres = product.product_presentations.create!(
      name: "Unidad",
      quantity_in_base_units: 1.0,
      price: 35.0,
      cost: 22.0
    )
    purchase.purchase_items.create!(
      product: product,
      product_presentation: pres,
      quantity: 10,
      unit_cost: 22.0
    )
    purchase.confirm!(@admin)

    initial_stock = product.reload.current_stock
    assert_equal 10.0, initial_stock
    initial_movements_count = InventoryMovement.count

    # Modificar imagen del producto
    patch api_v1_product_url(product),
          params: {
            product: {
              image: @sample_png_base64
            }
          },
          headers: @auth_headers,
          as: :json

    assert_response :ok
    product.reload
    assert product.image.attached?

    # Verificar que el stock y los movimientos están idénticos
    assert_equal initial_stock, product.current_stock
    assert_equal initial_movements_count, InventoryMovement.count

    # Eliminar imagen
    patch api_v1_product_url(product),
          params: {
            product: {
              remove_image: true
            }
          },
          headers: @auth_headers,
          as: :json

    assert_response :ok
    product.reload
    assert_not product.image.attached?

    # Verificar nuevamente que el stock no cambió
    assert_equal initial_stock, product.current_stock
    assert_equal initial_movements_count, InventoryMovement.count
  end
end
