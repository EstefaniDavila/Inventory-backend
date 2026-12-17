require "test_helper"

class CompanyTest < ActiveSupport::TestCase
  test "valida presencia de business_name" do
    c = Company.new(ruc: "20111111111", is_supplier: true)
    assert_not c.valid?
    assert c.errors[:business_name].any?
  end

  test "valida presencia de ruc si es proveedor" do
    c = Company.new(business_name: "Empresa Sin Ruc", is_supplier: true)
    assert_not c.valid?
    assert c.errors[:ruc].any?
  end

  test "valida unicidad de ruc" do
    Company.create!(ruc: "20555555555", business_name: "Empresa 1", is_supplier: true)
    c2 = Company.new(ruc: "20555555555", business_name: "Empresa 2", is_supplier: true)
    assert_not c2.valid?
    assert c2.errors[:ruc].any?
  end

  test "filtra por búsqueda y soft delete desactiva" do
    comp = Company.create!(ruc: "20777777777", business_name: "Distribuidora Los Andes", is_supplier: true, active: true)
    assert_includes Company.search_query("Andes"), comp

    comp.soft_delete
    assert_not comp.reload.active
  end
end
