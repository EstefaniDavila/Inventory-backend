require "test_helper"

class ProductBarcodeTest < ActiveSupport::TestCase
  test "barcode obligatorio y único" do
    b = ProductBarcode.new(product: products(:one), barcode: nil)
    assert_not b.valid?
    assert b.errors[:barcode].any?

    dup = ProductBarcode.new(product: products(:two), barcode: product_barcodes(:barcode_one).barcode)
    assert_not dup.valid?
    assert dup.errors[:barcode].any?
  end

  test "múltiples códigos por producto" do
    p = products(:one)
    assert p.product_barcodes.count >= 2
  end
end
