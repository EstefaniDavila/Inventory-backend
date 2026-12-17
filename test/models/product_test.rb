require "test_helper"

class ProductTest < ActiveSupport::TestCase
  test "creación válida con datos completos" do
    p = Product.new(
      category: categories(:suplementos),
      brand: brands(:tiens),
      name: "Colágeno Hidrolizado",
      base_unit: "sobre",
      public_price: 5.0,
      cost: 2.5,
      minimum_stock: 10
    )
    assert p.valid?
    assert_match(/^PRD-\d{6}$/, p.internal_code)
  end

  test "código interno único y manual respetado" do
    p = Product.create!(
      category: categories(:suplementos),
      internal_code: "PRD-CUSTOM-99",
      name: "Manual Code Product",
      base_unit: "unidad",
      public_price: 10.0,
      cost: 5.0
    )
    assert_equal "PRD-CUSTOM-99", p.internal_code

    dup = Product.new(
      category: categories(:suplementos),
      internal_code: "PRD-CUSTOM-99",
      name: "Duplicate Code Product",
      base_unit: "unidad"
    )
    assert_not dup.valid?
    assert_includes dup.errors[:internal_code], "has already been taken"
  end

  test "categoría obligatoria" do
    p = Product.new(name: "Sin Categoría", base_unit: "unidad", public_price: 1.0, cost: 0.5)
    assert_not p.valid?
    assert_includes p.errors[:category], "must exist"
  end

  test "marca es opcional" do
    p = Product.new(
      category: categories(:suplementos),
      brand: nil,
      name: "Genérico Sin Marca",
      base_unit: "frasco",
      public_price: 12.0,
      cost: 6.0
    )
    assert p.valid?
  end

  test "precio y costo deben ser mayores o iguales a cero" do
    p = Product.new(
      category: categories(:suplementos),
      name: "Test Precios",
      base_unit: "unidad",
      public_price: -5.0,
      cost: -1.0
    )
    assert_not p.valid?
    assert_includes p.errors[:public_price], "must be greater than or equal to 0"
    assert_includes p.errors[:cost], "must be greater than or equal to 0"
  end
end