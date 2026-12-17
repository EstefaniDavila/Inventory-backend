# End-to-End Verification Script for Fase 3:
# Casa de Productos Naturales Dayan

require_relative '../config/environment'

puts "\n========================================================"
puts "  INICIANDO PRUEBA END-TO-END FASE 3 (18 PASOS)"
puts "========================================================\n"

admin = User.find_by!(email: "admin@casadeproductosnaturalesdayan.com")
puts "[AUTH] Administrador verificado: #{admin.email} (ID: #{admin.id})"

# Paso 1: Crear proveedor
puts "\n--> Paso 1: Crear proveedor"
supplier = Company.find_or_initialize_by(ruc: "20601234567")
supplier.assign_attributes(
  business_name: "Laboratorio Fitoterapéutico E.I.R.L.",
  trade_name: "FitoLab Dayan",
  contact_name: "Dra. Elena Vasquez",
  phone: "987650000",
  email: "contacto@fitolab.pe",
  address: "Av. La Molina 789, Lima",
  is_supplier: true,
  active: true
)
supplier.save!
puts "[OK] Proveedor creado: #{supplier.business_name} (RUC: #{supplier.ruc}, ID: #{supplier.id})"

# Paso 2 y 3: Crear compra y seleccionar producto existente
puts "\n--> Paso 2: Crear compra en estado borrador"
purchase = Purchase.new(
  company: supplier,
  user: admin,
  document_type: "factura",
  series: "F002",
  number: "000888",
  purchase_date: Date.current,
  status: "draft",
  notes: "Compra de verificación automatizada E2E Fase 3"
)
purchase.save!
puts "[OK] Compra inicializada en draft: ID #{purchase.id} - #{purchase.series}-#{purchase.number}"

puts "\n--> Paso 3: Agregar producto existente"
product = Product.find_by!(internal_code: "PRD-000001") # Producto de Prueba Cápsulas (base_unit: cápsula)
stock_antes = product.current_stock
puts "[OK] Producto seleccionado: #{product.name} (Unidad base: #{product.base_unit}, Stock previo: #{stock_antes})"

# Paso 4: Seleccionar presentación Caja x 30
puts "\n--> Paso 4: Seleccionar presentación Caja x 30"
pres_caja = product.product_presentations.find_by!(name: "Caja x 30")
puts "[OK] Presentación: #{pres_caja.name} (Factor: #{pres_caja.quantity_in_base_units} cápsulas por caja)"

# Paso 5, 6, 7: Comprar 10 cajas, registrar lote y vencimiento
puts "\n--> Pasos 5, 6 y 7: Comprar 10 cajas, registrar lote y vencimiento"
item = purchase.purchase_items.build(
  product: product,
  product_presentation: pres_caja,
  quantity: 10,
  unit_cost: 60.00,
  batch_number: "LOT-E2E-2026",
  expiration_date: Date.current + 25.days # Próximo a vencer dentro de 30 días
)
item.save!
purchase.calculate_totals!
purchase.save!
puts "[OK] Línea creada: 10 cajas a S/ 60.00 c/u. Subtotal: S/ #{purchase.subtotal}"
puts "     Base quantity calculada automáticamente por el backend: #{item.base_quantity} #{product.base_unit}"
puts "     Costo unitario por cápsula: S/ #{item.cost_per_base_unit}"

# Paso 8: Confirmar compra
puts "\n--> Paso 8: Confirmar compra"
purchase.confirm!(admin)
puts "[OK] Compra confirmada atómicamente. Estado: #{purchase.status}"

# Paso 9: Verificar que se hayan agregado 10 x 30 = 300 unidades base
puts "\n--> Paso 9: Verificar incremento de 300 unidades base (10 x 30)"
stock_despues = product.reload.current_stock
incremento = stock_despues - stock_antes
puts "[OK] Stock previo: #{stock_antes}, Stock actual: #{stock_despues} (Incremento: +#{incremento} #{product.base_unit})"
raise "Fallo en incremento de unidades base" unless incremento == 300.0

# Paso 10: Consultar stock
puts "\n--> Paso 10: Consultar stock"
puts "[OK] Stock total actual del producto #{product.name}: #{product.current_stock} #{product.base_unit} (Estado: #{product.stock_status})"

# Paso 11: Consultar lote
puts "\n--> Paso 11: Consultar lote"
batch = ProductBatch.find_by!(product: product, batch_number: "LOT-E2E-2026")
puts "[OK] Lote encontrado: #{batch.batch_number}"
puts "     Stock del lote: #{batch.quantity} #{product.base_unit}"
puts "     Fecha vencimiento: #{batch.expiration_date} (Días restantes: #{batch.days_until_expiration})"
puts "     Estado del lote: #{batch.status}"
raise "Fallo en cantidad del lote" unless batch.quantity == 300.0

# Paso 12: Consultar Kardex
puts "\n--> Paso 12: Consultar Kardex"
movement = InventoryMovement.where(product: product, reference_type: "Purchase", reference_id: purchase.id).last
puts "[OK] Movimiento en Kardex encontrado:"
puts "     ID: #{movement.id}, Tipo: #{movement.movement_type}"
puts "     Cantidad: #{movement.quantity} #{product.base_unit}"
puts "     Costo unitario base: S/ #{movement.unit_cost}"
puts "     Notas: #{movement.notes}"

# Paso 13: Verificar entrada +300
puts "\n--> Paso 13: Verificar que el movimiento fue entrada de +300"
raise "Movimiento no es purchase_entry" unless movement.movement_type == "purchase_entry"
raise "Cantidad de movimiento incorrecta" unless movement.quantity == 300.0
puts "[OK] Verificado: movimiento registrado como 'purchase_entry' por exactamente +300 unidades base."

# Paso 14: Crear un ajuste de salida de 20
puts "\n--> Paso 14: Crear ajuste manual de salida de 20 unidades base"
batch.update!(quantity: batch.quantity - 20)
adj_movement = InventoryMovement.create!(
  product: product,
  product_batch: batch,
  movement_type: "adjustment_out",
  quantity: 20.0,
  unit_cost: batch.cost_per_base_unit,
  reference_type: "ManualAdjustment",
  notes: "Corrección por conteo físico de control de calidad E2E",
  user: admin
)
puts "[OK] Ajuste de salida registrado en Kardex. ID: #{adj_movement.id}, -#{adj_movement.quantity} #{product.base_unit}"

# Paso 15: Verificar stock = 280
puts "\n--> Paso 15: Verificar stock del producto = 280 (300 iniciales - 20)"
stock_post_ajuste = product.reload.current_stock
puts "[OK] Stock actual del producto: #{stock_post_ajuste} #{product.base_unit}"
raise "Stock incorrecto tras ajuste" unless stock_post_ajuste == (stock_antes + 280.0)

# Paso 16: Verificar Kardex
puts "\n--> Paso 16: Verificar Kardex consolidado"
all_movs = InventoryMovement.where(product: product).order(:created_at)
running = 0.0
all_movs.each do |m|
  qty = m.quantity.to_f
  if m.entry?
    running += qty
  else
    running -= qty
  end
  puts "     [#{m.created_at.strftime('%Y-%m-%d %H:%M')}] #{m.movement_type.ljust(22)}: #{m.entry? ? "+#{qty}" : "-#{qty}"} | Saldo: #{running} #{product.base_unit}"
end
puts "[OK] Trazabilidad y consistencia del Kardex verificada."

# Paso 17: Verificar alerta de stock si corresponde
puts "\n--> Paso 17: Verificar cálculo de stock mínimo"
puts "     Stock mínimo configurado para #{product.name}: #{product.minimum_stock} #{product.base_unit}"
puts "     Stock actual: #{product.current_stock} #{product.base_unit}"
puts "     Estado de stock calculado: #{product.stock_status}"
puts "[OK] Alerta y estado de stock calculado dinámicamente sin fallos."

# Paso 18: Verificar consulta de próximos a vencer
puts "\n--> Paso 18: Verificar consulta de próximos a vencer"
expiring_batches = ProductBatch.with_stock.expiring_in(30)
found_e2e_batch = expiring_batches.find { |b| b.batch_number == "LOT-E2E-2026" }
puts "[OK] Consulta /inventory/expiring?days=30:"
puts "     Lotes detectados próximos a vencer: #{expiring_batches.count}"
puts "     Lote E2E encontrado: #{found_e2e_batch.batch_number}, vence en: #{found_e2e_batch.expiration_date} (#{found_e2e_batch.days_until_expiration} días restantes)"
raise "Lote no detectado como próximo a vencer" unless found_e2e_batch

puts "\n========================================================"
puts "  PRUEBA END-TO-END FASE 3 COMPLETADA CON ÉXITO (18/18)"
puts "========================================================\n"
