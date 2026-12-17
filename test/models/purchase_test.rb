require "test_helper"

class PurchaseTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @company = companies(:one)
    @product = products(:one)
    @presentation = product_presentations(:pres_caja) # 30 capsules per box
  end

  test "calcula subtotal y cantidades base automáticamente en purchase_item" do
    purchase = Purchase.create!(
      company: @company,
      user: @user,
      document_type: "factura",
      series: "F001",
      number: "000001",
      purchase_date: Date.current,
      status: "draft"
    )

    item = purchase.purchase_items.create!(
      product: @product,
      product_presentation: @presentation,
      quantity: 10,
      unit_cost: 60.0,
      batch_number: "LOT-TEST-001",
      expiration_date: Date.current + 365.days
    )

    assert_equal 300.0, item.base_quantity # 10 cajas * 30 cápsulas
    assert_equal 2.0, item.cost_per_base_unit # 60 / 30 = 2.0
    assert_equal 600.0, item.subtotal # 10 * 60 = 600

    purchase.calculate_totals!
    assert_equal 600.0, purchase.subtotal
    assert_equal 600.0, purchase.total
  end

  test "confirmar compra crea lote y movimiento de kardex en unidad base" do
    purchase = Purchase.create!(
      company: @company,
      user: @user,
      document_type: "factura",
      series: "F001",
      number: "000002",
      purchase_date: Date.current,
      status: "draft"
    )

    purchase.purchase_items.create!(
      product: @product,
      product_presentation: @presentation,
      quantity: 5,
      unit_cost: 60.0,
      batch_number: "LOT-CONFIRM-1",
      expiration_date: Date.current + 300.days
    )

    assert_difference("InventoryMovement.count", 1) do
      assert_difference("ProductBatch.count", 1) do
        purchase.confirm!(@user)
      end
    end

    assert_equal "confirmed", purchase.reload.status

    batch = ProductBatch.find_by(product: @product, batch_number: "LOT-CONFIRM-1")
    assert_not_nil batch
    assert_equal 150.0, batch.quantity # 5 * 30
    assert_equal 2.0, batch.cost_per_base_unit

    movement = InventoryMovement.last
    assert_equal "purchase_entry", movement.movement_type
    assert_equal 150.0, movement.quantity
    assert_equal batch.id, movement.product_batch_id
    assert_equal @user.id, movement.user_id

    # Stock actual del producto debe reflejar 150
    assert_equal 150.0, @product.reload.current_stock
  end

  test "acumula stock en el mismo lote si se compra nuevamente" do
    batch = ProductBatch.create!(
      product: @product,
      batch_number: "LOT-ACCUMULATE",
      quantity: 100,
      cost_per_base_unit: 2.0,
      expiration_date: Date.current + 200.days
    )

    purchase = Purchase.create!(
      company: @company,
      user: @user,
      document_type: "factura",
      series: "F001",
      number: "000003",
      purchase_date: Date.current,
      status: "draft"
    )

    purchase.purchase_items.create!(
      product: @product,
      product_presentation: @presentation,
      quantity: 2, # 2 * 30 = 60
      unit_cost: 60.0,
      batch_number: "LOT-ACCUMULATE",
      expiration_date: Date.current + 200.days
    )

    assert_no_difference("ProductBatch.count") do
      purchase.confirm!(@user)
    end

    assert_equal 160.0, batch.reload.quantity # 100 + 60
  end

  test "cancelar compra confirmada revierte stock y registra movimiento inverso" do
    purchase = Purchase.create!(
      company: @company,
      user: @user,
      document_type: "boleta",
      series: "B001",
      number: "000004",
      purchase_date: Date.current,
      status: "draft"
    )

    purchase.purchase_items.create!(
      product: @product,
      product_presentation: @presentation,
      quantity: 3, # 3 * 30 = 90
      unit_cost: 60.0,
      batch_number: "LOT-CANCEL-1",
      expiration_date: Date.current + 180.days
    )

    purchase.confirm!(@user)
    assert_equal 90.0, @product.reload.current_stock

    assert_difference("InventoryMovement.count", 1) do
      purchase.cancel!(@user, "Error de digitación en factura")
    end

    assert_equal "cancelled", purchase.reload.status
    inv_mov = InventoryMovement.last
    assert_equal "purchase_cancellation", inv_mov.movement_type
    assert_equal 90.0, inv_mov.quantity

    # Stock vuelve a 0
    assert_equal 0.0, @product.reload.current_stock
    batch = ProductBatch.find_by(product: @product, batch_number: "LOT-CANCEL-1")
    assert_equal 0.0, batch.quantity
  end

  test "bloquea cancelación si generaría stock negativo" do
    purchase = Purchase.create!(
      company: @company,
      user: @user,
      document_type: "factura",
      series: "F001",
      number: "000005",
      purchase_date: Date.current,
      status: "draft"
    )

    purchase.purchase_items.create!(
      product: @product,
      product_presentation: @presentation,
      quantity: 2, # 60 base units
      unit_cost: 60.0,
      batch_number: "LOT-NEG-1",
      expiration_date: Date.current + 180.days
    )

    purchase.confirm!(@user)

    # Simular una salida manual de 50 unidades base
    InventoryMovement.create!(
      product: @product,
      movement_type: "adjustment_out",
      quantity: 50.0,
      unit_cost: 2.0,
      user: @user,
      notes: "Ajuste previo"
    )
    # Stock actual del producto = 60 - 50 = 10
    # La compra fue de 60. Cancelarla requeriría restar 60, lo cual generaría stock de -50.
    assert_raises StandardError do
      purchase.cancel!(@user, "Intento de cancelación")
    end

    assert_equal "confirmed", purchase.reload.status
  end
end
