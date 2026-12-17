# frozen_string_literal: true

puts "=================================================="
puts "LIMPIEZA DE DATOS FICTICIOS — PRE-PRODUCCIÓN"
puts "Casa de Productos Naturales Dayan"
puts "=================================================="

ActiveRecord::Base.transaction do
  puts "\n[1/5] Eliminando registros de Ventas y Caja..."
  payments_count = SalePayment.delete_all
  sale_items_count = SaleItem.delete_all
  sales_count = Sale.delete_all
  shifts_count = CashShift.delete_all
  puts "  - Pagos eliminados: #{payments_count}"
  puts "  - Ítems de venta eliminados: #{sale_items_count}"
  puts "  - Ventas eliminadas: #{sales_count}"
  puts "  - Turnos de caja eliminados: #{shifts_count}"

  puts "\n[2/5] Eliminando registros de Inventario, Kardex y Compras..."
  movements_count = InventoryMovement.delete_all
  purchase_items_count = PurchaseItem.delete_all
  purchases_count = Purchase.delete_all
  batches_count = ProductBatch.delete_all
  puts "  - Movimientos de Kardex eliminados: #{movements_count}"
  puts "  - Ítems de compras eliminados: #{purchase_items_count}"
  puts "  - Compras eliminadas: #{purchases_count}"
  puts "  - Lotes eliminados: #{batches_count}"

  puts "\n[3/5] Eliminando Catálogo (Productos, Presentaciones, Códigos, Proveedores, Marcas, Categorías)..."
  presentations_count = ProductPresentation.delete_all
  barcodes_count = ProductBarcode.delete_all
  products_count = Product.delete_all
  companies_count = Company.delete_all
  brands_count = Brand.delete_all
  categories_count = Category.delete_all
  puts "  - Presentaciones eliminadas: #{presentations_count}"
  puts "  - Códigos de barras eliminados: #{barcodes_count}"
  puts "  - Productos eliminados: #{products_count}"
  puts "  - Proveedores eliminados: #{companies_count}"
  puts "  - Marcas eliminadas: #{brands_count}"
  puts "  - Categorías eliminadas: #{categories_count}"

  if defined?(ActiveStorage)
    ActiveStorage::Attachment.delete_all rescue nil
    ActiveStorage::Blob.delete_all rescue nil
    ActiveStorage::VariantRecord.delete_all rescue nil
  end

  puts "\n[4/5] Reiniciando secuencias de ID en PostgreSQL..."
  cleared_tables = [
    "sale_payments", "sale_items", "sales", "cash_shifts",
    "inventory_movements", "purchase_items", "purchases", "product_batches",
    "product_presentations", "product_barcodes", "products", "companies",
    "brands", "categories"
  ]

  cleared_tables.each do |tbl|
    ActiveRecord::Base.connection.reset_pk_sequence!(tbl) rescue nil
  end
  puts "  - Secuencias de tablas reseteadas a 1."

  puts "\n[5/5] Verificando Configuración Real y Administrador..."
  setting = BusinessSetting.find_or_initialize_by(id: 1)
  setting.nombre_comercial = "Casa de Productos Naturales Dayan"
  setting.save!
  puts "  - Configuración del Negocio: #{setting.nombre_comercial} (CONSERVADO)"

  admin_email = ENV.fetch("ADMIN_EMAIL", "admin@casadeproductosnaturalesdayan.com").to_s.strip.downcase
  admin_pass = ENV["ADMIN_PASSWORD"].presence || "AdminDayan2026!Seguro"

  admin = User.find_or_initialize_by(email: admin_email)
  admin.name = "Administrador"
  admin.password = admin_pass
  admin.password_confirmation = admin_pass
  admin.role = "admin"
  admin.save!
  puts "  - Administrador verificado y seguro: #{admin.email} (CONSERVADO)"
end

puts "\n=================================================="
puts "RECUENTO FINAL TRAS LA LIMPIEZA:"
puts "=================================================="
tables = {
  "Usuarios (Admin)"        => User.count,
  "Configuración Negocio"   => BusinessSetting.count,
  "Categorías"              => Category.count,
  "Marcas"                  => Brand.count,
  "Proveedores"             => Company.count,
  "Productos"               => Product.count,
  "Códigos de barras"       => ProductBarcode.count,
  "Presentaciones"          => ProductPresentation.count,
  "Lotes"                   => ProductBatch.count,
  "Movimientos de Kardex"   => InventoryMovement.count,
  "Compras"                 => Purchase.count,
  "Detalles de Compras"     => PurchaseItem.count,
  "Turnos de Caja"          => CashShift.count,
  "Ventas"                  => Sale.count,
  "Detalles de Ventas"      => SaleItem.count,
  "Pagos de Ventas"         => SalePayment.count
}

tables.each do |label, count|
  status = count.zero? ? "✓ VACÍO (0)" : (["Usuarios (Admin)", "Configuración Negocio"].include?(label) ? "✓ CONSERVADO (#{count})" : "⚠️ #{count}")
  puts "#{label.ljust(26)}: #{status}"
end
puts "=================================================="
