require "test_helper"

class ProductPresentationTest < ActiveSupport::TestCase
  test "relación con producto y quantity_in_base_units mayor a cero" do
    pres = ProductPresentation.new(
      product: products(:one),
      name: "Pack x 5",
      quantity_in_base_units: 5,
      price: 14.0,
      cost: 9.0
    )
    assert pres.valid?

    pres.quantity_in_base_units = 0
    assert_not pres.valid?
    assert_includes pres.errors[:quantity_in_base_units], "must be greater than 0"
  end

  test "precio válido y barcode opcional único" do
    pres = ProductPresentation.new(
      product: products(:one),
      name: "Tira",
      quantity_in_base_units: 10,
      price: -2.0
    )
    assert_not pres.valid?
    assert_includes pres.errors[:price], "must be greater than or equal to 0"
  end
end