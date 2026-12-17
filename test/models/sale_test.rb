require "test_helper"

class SaleTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @category = Category.first || Category.create!(name: "Categoría POS")
    @brand = Brand.first || Brand.create!(name: "Marca POS")

    @product = Product.create!(
      name: "Hierro Gomitas Test",
      internal_code: "PRD-HG-TEST",
      category: @category,
      brand: @brand,
      base_unit: "unidad",
      public_price: 35.0,
      cost: 15.0,
      minimum_stock: 5,
      tracks_expiration: true,
      active: true
    )

    @barcode = ProductBarcode.create!(
      product: @product,
      barcode: "7751234567890",
      barcode_type: "EAN-13",
      is_primary: true,
      active: true
    )

    @caja_presentation = ProductPresentation.create!(
      product: @product,
      name: "Caja x30",
      quantity_in_base_units: 30.0,
      price: 1050.0,
      cost: 450.0,
      barcode: "7759999999999",
      can_be_sold: true,
      active: true
    )

    # Initial stock via purchase_entry: 35 units with batch
    @batch = ProductBatch.create!(
      product: @product,
      batch_number: "LOT-HG-01",
      expiration_date: Date.current + 1.year,
      quantity: 35.0,
      cost_per_base_unit: 15.0,
      active: true
    )

    InventoryMovement.create!(
      product: @product,
      product_batch: @batch,
      movement_type: "purchase_entry",
      quantity: 35.0,
      unit_cost: 15.0,
      reference_type: "InitialStock",
      reference_id: 1,
      notes: "Stock inicial para pruebas",
      user: @user
    )
  end

  test "A & H & I & M & N & O: creates simple sale with cash payment, calculates change and reduces stock" do
    assert_equal 35.0, @product.current_stock

    sale = Sale.create_and_process!(
      {
        customer_name: "Consumidor Final",
        document_type: "boleta",
        items: [
          {
            product_id: @product.id,
            quantity: 2.0,
            unit_price: 35.0
          }
        ],
        payments: [
          {
            payment_method: "cash",
            amount: 70.0,
            amount_tendered: 100.0,
            change_amount: 30.0
          }
        ]
      },
      user: @user
    )

    assert sale.persisted?
    assert_equal "completed", sale.status
    assert_equal 70.0, sale.total.to_f
    assert_equal "B001", sale.series
    assert sale.sale_number.present?
    assert_equal @user.id, sale.user_id

    # Stock should be 35 - 2 = 33
    @product.reload
    assert_equal 33.0, @product.current_stock

    # Batch quantity reduced
    @batch.reload
    assert_equal 33.0, @batch.quantity.to_f

    # Inventory movement created
    mov = InventoryMovement.where(reference_type: "Sale", reference_id: sale.id, movement_type: "sale").last
    assert_not_nil mov
    assert_equal 2.0, mov.quantity.to_f
    assert_equal @product.id, mov.product_id
    assert_equal @batch.id, mov.product_batch_id
  end

  test "D & E: sale with presentation respects base quantity multiplier" do
    assert_equal 35.0, @product.current_stock

    sale = Sale.create_and_process!(
      {
        customer_name: "Juan Perez",
        document_type: "factura",
        items: [
          {
            product_id: @product.id,
            product_presentation_id: @caja_presentation.id,
            quantity: 1.0, # 1 caja = 30 unidades base
            unit_price: 1050.0
          }
        ],
        payments: [
          {
            payment_method: "cash",
            amount: 1050.0,
            amount_tendered: 1050.0,
            change_amount: 0.0
          }
        ]
      },
      user: @user
    )

    assert_equal "completed", sale.status
    assert_equal 1050.0, sale.total.to_f
    assert_equal "F001", sale.series

    # Stock reduced by 30 units: 35 - 30 = 5
    @product.reload
    assert_equal 5.0, @product.current_stock
  end

  test "F & P: blocks sale when requested quantity exceeds available stock" do
    assert_equal 35.0, @product.current_stock

    # Try selling 36 units (available: 35)
    assert_raises StandardError do
      Sale.create_and_process!(
        {
          customer_name: "Consumidor Final",
          document_type: "boleta",
          items: [
            {
              product_id: @product.id,
              quantity: 36.0,
              unit_price: 35.0
            }
          ],
          payments: [
            {
              payment_method: "cash",
              amount: 1260.0
            }
          ]
        },
        user: @user
      )
    end

    # Stock must remain unchanged
    @product.reload
    assert_equal 35.0, @product.current_stock
  end

  test "G: creates sale with discount" do
    sale = Sale.create_and_process!(
      {
        customer_name: "Consumidor Final",
        document_type: "boleta",
        discount: 10.0,
        items: [
          {
            product_id: @product.id,
            quantity: 2.0,
            unit_price: 35.0
          }
        ],
        payments: [
          {
            payment_method: "cash",
            amount: 60.0 # 70 - 10 discount = 60
          }
        ]
      },
      user: @user
    )

    assert_equal 70.0, sale.subtotal.to_f
    assert_equal 10.0, sale.discount.to_f
    assert_equal 60.0, sale.total.to_f
  end

  test "J & K & L: creates sale with mixed payment (cash + yape_plin)" do
    sale = Sale.create_and_process!(
      {
        customer_name: "Cliente Mixto",
        document_type: "boleta",
        items: [
          {
            product_id: @product.id,
            quantity: 2.0,
            unit_price: 35.0
          }
        ],
        payments: [
          {
            payment_method: "cash",
            amount: 40.0
          },
          {
            payment_method: "yape_plin",
            amount: 30.0,
            reference: "OP-123456"
          }
        ]
      },
      user: @user
    )

    assert_equal 70.0, sale.total.to_f
    assert_equal 2, sale.sale_payments.count
    assert_equal 40.0, sale.sale_payments.find_by(payment_method: "cash").amount.to_f
    assert_equal 30.0, sale.sale_payments.find_by(payment_method: "yape_plin").amount.to_f
  end

  test "T: cancelling a sale reverts stock and restores batch quantity" do
    sale = Sale.create_and_process!(
      {
        customer_name: "Consumidor Final",
        items: [
          {
            product_id: @product.id,
            quantity: 5.0,
            unit_price: 35.0
          }
        ],
        payments: [
          {
            payment_method: "cash",
            amount: 175.0
          }
        ]
      },
      user: @user
    )

    @product.reload
    assert_equal 30.0, @product.current_stock
    @batch.reload
    assert_equal 30.0, @batch.quantity.to_f

    # Cancel sale
    sale.cancel!(@user, "Cliente devolvió el producto")
    assert_equal "cancelled", sale.status

    # Stock restored to 35
    @product.reload
    assert_equal 35.0, @product.current_stock
    @batch.reload
    assert_equal 35.0, @batch.quantity.to_f

    # Reversion movement exists
    reversal = InventoryMovement.where(reference_type: "Sale", reference_id: sale.id, movement_type: "sale_cancellation").last
    assert_not_nil reversal
    assert_equal 5.0, reversal.quantity.to_f
  end
end
