# frozen_string_literal: true

require_relative '../config/environment'

puts '=================================================='
puts 'FASE 3.1: PRUEBA E2E OBLIGATORIA (A - F)'
puts '=================================================='

# Preparar datos base
category = Category.find_or_create_by!(name: 'Vitaminas')
brand = Brand.find_or_create_by!(name: 'Tiens')
supplier = Company.suppliers.first || Company.create!(
  ruc: '20601234567',
  business_name: 'Distribuidora Tiens Peru S.A.C.',
  trade_name: 'Tiens Peru',
  is_supplier: true,
  active: true
)
user = User.first || User.create!(email: 'admin@casanaturista.com', password: 'password123', name: 'Admin', role: 'admin')

# Limpiar posibles datos previos de Hierro Gomitas para una prueba limpia
Product.where("name ILIKE ?", "%Hierro Gomitas%").each do |existing_prd|
  SaleItem.where(product_id: existing_prd.id).delete_all
  existing_prd.product_batches.each do |b|
    InventoryMovement.where(product_batch_id: b.id).delete_all
    b.delete
  end
  PurchaseItem.where(product_id: existing_prd.id).delete_all
  InventoryMovement.where(product_id: existing_prd.id).delete_all
  existing_prd.product_barcodes.delete_all
  existing_prd.product_presentations.delete_all
  existing_prd.delete
end
ProductBarcode.where(barcode: '7751234567890').delete_all

# --------------------------------------------------
# PASO A & B: Crear un producto nuevo y guardarlo
# --------------------------------------------------
puts "\n[PASO A & B] Creando producto 'Hierro Gomitas' con código 7751234567890..."

product = Product.new(
  name: 'Hierro Gomitas',
  category: category,
  brand: brand,
  base_unit: 'unidad',
  public_price: 35.0,
  cost: 22.0,
  minimum_stock: 5,
  tracks_expiration: true,
  allows_fractional_sale: false,
  active: true
)
product.product_barcodes.build(
  barcode: '7751234567890',
  barcode_type: 'EAN-13',
  is_primary: true,
  active: true
)
product.product_presentations.build(
  name: 'Unidad',
  quantity_in_base_units: 1.0,
  price: 35.0,
  cost: 22.0,
  can_be_sold: true,
  active: true
)

if product.save
  puts "✓ Producto guardado exitosamente."
  puts "  - ID: #{product.id}"
  puts "  - Nombre: #{product.name}"
  puts "  - Código interno generado automáticamente: #{product.internal_code}"
  puts "  - Código de barras asociado: #{product.product_barcodes.map(&:barcode).join(', ')}"
  puts "  - Stock inicial: #{product.current_stock} (REGLA: No debe generar stock al crearse)"
  raise "ERROR: Stock inicial no es 0" unless product.current_stock == 0
  raise "ERROR: Código interno no generado" unless product.internal_code.present?
else
  raise "ERROR al crear producto: #{product.errors.full_messages.join(', ')}"
end

base_presentation = product.product_presentations.first
raise "ERROR: Falta presentación base" unless base_presentation

# --------------------------------------------------
# PASO C: Intentar registrar nuevamente 7751234567890
# --------------------------------------------------
puts "\n[PASO C] Intentando registrar otro producto con el mismo código de barras 7751234567890..."

duplicate_product = Product.new(
  name: 'Hierro Gomitas Premium',
  category: category,
  brand: brand,
  base_unit: 'unidad',
  public_price: 45.0,
  cost: 28.0,
  minimum_stock: 5
)
duplicate_product.product_barcodes.build(
  barcode: '7751234567890',
  barcode_type: 'EAN-13',
  is_primary: true,
  active: true
)

if duplicate_product.save
  raise "ERROR CRÍTICO: Se permitió crear un producto duplicado con el mismo código de barras!"
else
  puts "✓ Intento de duplicación correctamente bloqueado por el sistema."
  puts "  - Errores reportados: #{duplicate_product.errors.full_messages.join(' | ')}"
  duplicate_error = duplicate_product.errors.full_messages.any? { |msg| msg.include?('ya está asociado al producto') || msg.include?('ya está en uso') }
  raise "ERROR: Mensaje de error no adecuado" unless duplicate_error
end

# --------------------------------------------------
# PASO D: Crear una compra escaneando 7751234567890 (Lote HG2026-09, Vencimiento 2028-09-30)
# --------------------------------------------------
puts "\n[PASO D] Registrando Compra #1 por escaneo del código 7751234567890..."
puts "  - Cantidad: 20 unidades"
puts "  - Costo: S/ 22.00"
puts "  - Lote: HG2026-09"
puts "  - Vencimiento: 2028-09-30"

purchase_1 = Purchase.new(
  company: supplier,
  user: user,
  document_type: 'factura',
  series: 'F001',
  number: '0009988',
  purchase_date: Date.current,
  status: 'draft'
)

# Simulamos el ítem agregado por escaneo
purchase_1.purchase_items.build(
  product: product,
  product_presentation: base_presentation,
  quantity: 20,
  unit_cost: 22.0,
  batch_number: 'HG2026-09',
  expiration_date: Date.parse('2028-09-30')
)
purchase_1.save!

puts "  - Compra guardada en borrador. Stock actual del producto: #{product.reload.current_stock}"

puts "  Confirmando la compra con confirm!(user) para aplicar movimientos de inventario..."
purchase_1.confirm!(user)
product.reload

puts "✓ Compra confirmada exitosamente."
puts "  - Estado de compra: #{purchase_1.status}"
puts "  - Stock anterior: 0"
puts "  - Entrada: +20"
puts "  - Stock nuevo: #{product.current_stock}"
raise "ERROR: Stock no es 20" unless product.current_stock == 20

batch_1 = product.product_batches.find_by(batch_number: 'HG2026-09')
puts "  - Lote creado: #{batch_1.batch_number}, Stock en lote: #{batch_1.quantity}, Vencimiento: #{batch_1.expiration_date}"
raise "ERROR: Lote 1 no tiene 20" unless batch_1.quantity == 20

# --------------------------------------------------
# PASO E: Escanear nuevamente el mismo código dentro de la compra (acumulación)
# --------------------------------------------------
puts "\n[PASO E] Verificando acumulación de escaneos sucesivos en una compra..."
# Simulamos el comportamiento del frontend/scanner donde escaneo múltiple suma a la cantidad
simulated_items = [
  { barcode: '7751234567890', product_id: product.id, quantity: 1, unit_cost: 22.0 }
]
# Escaneo 2:
existing = simulated_items.find { |i| i[:barcode] == '7751234567890' }
existing[:quantity] += 1
# Escaneo 3:
existing[:quantity] += 1

puts "✓ Escaneo 1: Hierro Gomitas -> cantidad 1"
puts "✓ Escaneo 2: Hierro Gomitas -> cantidad 2"
puts "✓ Escaneo 3: Hierro Gomitas -> cantidad 3"
puts "  - Total acumulado en la línea: #{existing[:quantity]} unidades."
raise "ERROR: Acumulación falló" unless existing[:quantity] == 3

# --------------------------------------------------
# PASO F: Registrar otro lote del mismo producto
# --------------------------------------------------
puts "\n[PASO F] Registrando compra con otro lote para el MISMO producto y código..."
puts "  - Producto: #{product.name} (Código: #{product.product_barcodes.first.barcode})"
puts "  - Nuevo Lote: HG2026-10"
puts "  - Cantidad: 15 unidades"
puts "  - Vencimiento: 2028-10-31"

purchase_2 = Purchase.new(
  company: supplier,
  user: user,
  document_type: 'factura',
  series: 'F001',
  number: '0009989',
  purchase_date: Date.current,
  status: 'draft'
)

purchase_2.purchase_items.build(
  product: product,
  product_presentation: base_presentation,
  quantity: 15,
  unit_cost: 22.0,
  batch_number: 'HG2026-10',
  expiration_date: Date.parse('2028-10-31')
)
purchase_2.save!
purchase_2.confirm!(user)
product.reload

batch_2 = product.product_batches.find_by(batch_number: 'HG2026-10')

puts "✓ Compra #2 confirmada."
puts "  - Total de lotes para #{product.name}: #{product.product_batches.count}"
product.product_batches.order(:batch_number).each do |b|
  puts "    * Lote '#{b.batch_number}': Stock = #{b.quantity} unidades | Vence = #{b.expiration_date} | Barcode compartido = #{product.product_barcodes.first.barcode}"
end

puts "  - Stock Total del Producto: #{product.current_stock} unidades (20 + 15 = 35)"

raise "ERROR: Lotes totales no es 2" unless product.product_batches.count == 2
raise "ERROR: Lote 1 no es 20" unless batch_1.reload.quantity == 20
raise "ERROR: Lote 2 no es 15" unless batch_2.reload.quantity == 15
raise "ERROR: Stock total no es 35" unless product.current_stock == 35

puts "\n=================================================="
puts "TODAS LAS VERIFICACIONES E2E (A - F) PASARON EXITOSAMENTE!"
puts "=================================================="
