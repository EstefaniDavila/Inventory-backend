require "test_helper"

class InventoryMovementTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @product = products(:one)
  end

  test "valida tipos de movimiento permitidos y cantidad positiva" do
    m_inv = InventoryMovement.new(
      product: @product,
      user: @user,
      movement_type: "invalid_type",
      quantity: 10,
      unit_cost: 1.0
    )
    assert_not m_inv.valid?
    assert m_inv.errors[:movement_type].any?

    m_zero = InventoryMovement.new(
      product: @product,
      user: @user,
      movement_type: "purchase_entry",
      quantity: 0,
      unit_cost: 1.0
    )
    assert_not m_zero.valid?
    assert m_zero.errors[:quantity].any?

    m_valid = InventoryMovement.new(
      product: @product,
      user: @user,
      movement_type: "purchase_entry",
      quantity: 15,
      unit_cost: 2.0
    )
    assert m_valid.valid?
    assert m_valid.entry?
    assert_not m_valid.exit?
  end
end
