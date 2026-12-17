require "test_helper"

class CategoryTest < ActiveSupport::TestCase
  test "creación válida" do
    cat = Category.new(name: "Extractos Naturales", description: "Hierbas", active: true)
    assert cat.valid?
  end

  test "nombre obligatorio" do
    cat = Category.new(name: nil)
    assert_not cat.valid?
    assert_includes cat.errors[:name], "can't be blank"
  end

  test "nombre único" do
    existente = categories(:suplementos)
    dup = Category.new(name: existente.name.upcase)
    assert_not dup.valid?
    assert_includes dup.errors[:name], "has already been taken"
  end

  test "soft delete desactiva la categoría" do
    cat = categories(:suplementos)
    cat.soft_delete
    assert_not cat.active
  end
end