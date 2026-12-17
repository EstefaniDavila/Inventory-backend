require "test_helper"

class BusinessSettingTest < ActiveSupport::TestCase
  test "debe ser válido con nombre_comercial" do
    setting = BusinessSetting.new(nombre_comercial: "Casa de Productos Naturales Dayan")
    assert setting.valid?
  end

  test "requiere nombre_comercial" do
    setting = BusinessSetting.new(nombre_comercial: nil)
    assert_not setting.valid?
    assert_includes setting.errors[:nombre_comercial], "can't be blank"
  end

  test "método .current retorna la configuración activa" do
    current = BusinessSetting.current
    assert_not_nil current
    assert_equal "Casa de Productos Naturales Dayan", current.nombre_comercial
  end
end