require "test_helper"

class CashShiftTest < ActiveSupport::TestCase
  setup do
    @user = users(:one)
    @category = Category.first || Category.create!(name: "Categoría POS")
    @product = Product.create!(
      name: "Tónico Test",
      internal_code: "PRD-TONIC-TEST",
      category: @category,
      base_unit: "frasco",
      public_price: 20.0,
      cost: 10.0,
      active: true
    )
    InventoryMovement.create!(
      product: @product,
      movement_type: "adjustment_in",
      quantity: 50.0,
      unit_cost: 10.0,
      notes: "Stock inicial",
      user: @user
    )
  end

  test "R & S: cash shift opening, sales association, and closing with expected cash calculation" do
    # Open shift with S/ 200.00
    shift = CashShift.create!(
      user: @user,
      initial_amount: 200.0,
      opened_at: Time.current,
      status: "open"
    )

    assert_equal "open", shift.status
    assert_equal 200.0, shift.initial_amount.to_f
    assert_equal shift, CashShift.current_for(@user)

    # Make sale with cash S/ 40.00
    Sale.create_and_process!(
      {
        customer_name: "Cliente 1",
        items: [{ product_id: @product.id, quantity: 2, unit_price: 20.0 }],
        payments: [{ payment_method: "cash", amount: 40.0 }]
      },
      user: @user,
      cash_shift: shift
    )

    # Make sale with Yape S/ 20.00
    Sale.create_and_process!(
      {
        customer_name: "Cliente 2",
        items: [{ product_id: @product.id, quantity: 1, unit_price: 20.0 }],
        payments: [{ payment_method: "yape_plin", amount: 20.0 }]
      },
      user: @user,
      cash_shift: shift
    )

    assert_equal 40.0, shift.cash_sales_total.to_f
    assert_equal 20.0, shift.yape_plin_sales_total.to_f
    assert_equal 60.0, shift.total_sales.to_f

    # Expected cash = Initial (200) + Cash Sales (40) = 240.00
    assert_equal 240.0, shift.calculate_expected_cash.to_f

    # Close shift with counted cash = 240.00
    shift.close!(240.0, "Cierre cuadrado")

    assert_equal "closed", shift.status
    assert_not_nil shift.closed_at
    assert_equal 240.0, shift.expected_cash_amount.to_f
    assert_equal 240.0, shift.counted_cash_amount.to_f
    assert_equal 0.0, shift.difference.to_f
    assert_nil CashShift.current_for(@user)
  end
end
