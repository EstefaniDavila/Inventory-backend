require "test_helper"

class BrandTest < ActiveSupport::TestCase
  test "creación válida" do
    b = Brand.new(name: "Herbalia", description: "Línea nueva", active: true)
    assert b.valid?
  end

  test "nombre obligatorio" do
    b = Brand.new(name: nil)
    assert_not b.valid?
    assert_includes b.errors[:name], "can't be blank"
  end

  test "nombre único" do
    existente = brands(:tiens)
    dup = Brand.new(name: existente.name.downcase)
    assert_not dup.valid?
    assert_includes dup.errors[:name], "has already been taken"
  end
end