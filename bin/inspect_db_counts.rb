tables = {
  "users" => User.count,
  "business_settings" => BusinessSetting.count,
  "categories" => Category.count,
  "brands" => Brand.count,
  "companies" => Company.count,
  "products" => Product.count,
  "product_barcodes" => ProductBarcode.count,
  "product_presentations" => ProductPresentation.count,
  "product_batches" => ProductBatch.count,
  "inventory_movements" => InventoryMovement.count,
  "purchases" => Purchase.count,
  "purchase_items" => PurchaseItem.count,
  "cash_shifts" => CashShift.count,
  "sales" => Sale.count,
  "sale_items" => SaleItem.count,
  "sale_payments" => SalePayment.count
}
tables.each { |tbl, count| puts "#{tbl.ljust(25)}: #{count}" }
