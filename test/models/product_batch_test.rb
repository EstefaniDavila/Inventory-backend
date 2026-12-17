require "test_helper"

class ProductBatchTest < ActiveSupport::TestCase
  setup do
    @product = products(:one)
  end

  test "valida presencia de lote y cantidades no negativas" do
    b = ProductBatch.new(product: @product, batch_number: "")
    assert_not b.valid?
    assert b.errors[:batch_number].any?

    b2 = ProductBatch.new(product: @product, batch_number: "LOT-1", quantity: -5)
    assert_not b2.valid?
    assert b2.errors[:quantity].any?
  end

  test "calcula estado y días para vencimiento" do
    b_vigente = ProductBatch.create!(
      product: @product,
      batch_number: "VIG-001",
      quantity: 50,
      cost_per_base_unit: 1.5,
      expiration_date: Date.current + 90.days
    )
    assert_equal "Vigente", b_vigente.status
    assert_equal 90, b_vigente.days_until_expiration

    b_proximo = ProductBatch.create!(
      product: @product,
      batch_number: "PROX-001",
      quantity: 30,
      cost_per_base_unit: 1.5,
      expiration_date: Date.current + 15.days
    )
    assert_equal "Próximo a vencer", b_proximo.status

    b_vencido = ProductBatch.create!(
      product: @product,
      batch_number: "VENC-001",
      quantity: 20,
      cost_per_base_unit: 1.5,
      expiration_date: Date.current - 5.days
    )
    assert_equal "Vencido", b_vencido.status

    b_sinstock = ProductBatch.create!(
      product: @product,
      batch_number: "ZERO-001",
      quantity: 0,
      cost_per_base_unit: 1.5,
      expiration_date: Date.current + 60.days
    )
    assert_equal "Sin stock", b_sinstock.status
  end
end
