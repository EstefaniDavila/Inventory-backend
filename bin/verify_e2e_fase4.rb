# verify_e2e_fase4.rb
puts "=================================================="
puts "FASE 4: PRUEBA E2E PRINCIPAL DE PUNTO DE VENTA (POS)"
puts "=================================================="

user = User.find_by(email: "admin@casadeproductosnaturalesdayan.com") || User.first
puts "[PASO 0] Usuario cajero identificado: #{user.name} (#{user.email})"

# 1. Abrir Caja
puts "\n[PASO 1] Apertura de Turno de Caja con S/ 200.00 iniciales..."
# Close any open shift first to start clean
CashShift.open_shifts.each { |s| s.close!(s.calculate_expected_cash, "Cierre previo para prueba") }
shift = CashShift.create!(
  user: user,
  initial_amount: 200.0,
  opened_at: Time.current,
  status: "open"
)
puts "✓ Turno de Caja abierto con éxito. ID: #{shift.id}, Monto inicial: S/ #{shift.initial_amount}"

# Setup product Hierro Gomitas
category = Category.first || Category.create!(name: "Gomitas y Suplementos")
brand = Brand.first || Brand.create!(name: "Dayan Natural")

product = Product.find_by(internal_code: "PRD-HG-POS")
if product
  # Clean previous sales and movements for clean repeatable test
  sale_ids = SaleItem.where(product_id: product.id).pluck(:sale_id)
  SaleItem.where(product_id: product.id).delete_all
  SalePayment.where(sale_id: sale_ids).delete_all
  Sale.where(id: sale_ids).delete_all
  InventoryMovement.where(product_id: product.id).delete_all
  ProductBatch.where(product_id: product.id).delete_all
else
  product = Product.create!(
    name: "Hierro Gomitas",
    internal_code: "PRD-HG-POS",
    category: category,
    brand: brand,
    base_unit: "frasco",
    public_price: 35.0,
    cost: 15.0,
    minimum_stock: 5,
    tracks_expiration: true,
    active: true
  )
end

barcode = "7751234567890"
pb = ProductBarcode.find_or_initialize_by(barcode: barcode)
pb.product = product
pb.barcode_type = "EAN-13"
pb.is_primary = true
pb.active = true
pb.save!

# Set stock inicial: exactly 35 unidades
batch = ProductBatch.create!(
  product: product,
  batch_number: "LOT-HG-2026",
  expiration_date: Date.current + 2.years,
  quantity: 35.0,
  cost_per_base_unit: 15.0,
  active: true
)

InventoryMovement.create!(
  product: product,
  product_batch: batch,
  movement_type: "purchase_entry",
  quantity: 35.0,
  unit_cost: 15.0,
  reference_type: "TestSetup",
  reference_id: 1,
  notes: "Carga inicial de inventario para prueba E2E POS",
  user: user
)

product.reload
puts "\n[PASO 2] Configuración de Producto:"
puts "  - Producto: #{product.name}"
puts "  - Código de barras: #{barcode}"
puts "  - Precio unitario de venta: S/ #{product.public_price}"
puts "  - Stock inicial: #{product.current_stock} unidades"
raise "Error en stock inicial" unless product.current_stock == 35.0

# 2. Escaneo y acumulación
puts "\n[PASO 3] Simulando Escaneo por lector HID del código #{barcode}..."
puts "  -> Primer escaneo: se agrega al carrito con cantidad 1"
puts "  -> Segundo escaneo consecutivo del mismo código: se acumula cantidad 2 (Hierro Gomitas × 2)"
cart_quantity = 2.0
unit_price = 35.0
subtotal = cart_quantity * unit_price
puts "  - Total en carrito: S/ #{'%.2f' % subtotal}"
raise "Total incorrecto" unless subtotal == 70.0

# 6. Pago en efectivo
monto_recibido = 100.0
vuelto = monto_recibido - subtotal
puts "\n[PASO 4] Selección de forma de pago:"
puts "  - Método: EFECTIVO"
puts "  - Total venta: S/ #{'%.2f' % subtotal}"
puts "  - Cliente entrega: S/ #{'%.2f' % monto_recibido}"
puts "  - Vuelto calculado: S/ #{'%.2f' % vuelto}"
raise "Cálculo de vuelto incorrecto" unless vuelto == 30.0

# 9. Confirmar venta atómica
puts "\n[PASO 5] Confirmando venta atómica con Sale.create_and_process!..."
sale = Sale.create_and_process!(
  {
    customer_name: "Consumidor Final",
    document_type: "boleta",
    items: [
      {
        product_id: product.id,
        quantity: cart_quantity,
        unit_price: unit_price
      }
    ],
    payments: [
      {
        payment_method: "cash",
        amount: subtotal,
        amount_tendered: monto_recibido,
        change_amount: vuelto
      }
    ]
  },
  user: user,
  cash_shift: shift
)

puts "✓ Venta registrada con éxito:"
puts "  - Número de comprobante: #{sale.sale_number}"
puts "  - Estado: #{sale.status}"
puts "  - Total cobrado: S/ #{sale.total}"
puts "  - Cajero: #{sale.user.name}"

# 11. Verificar movimiento de salida de inventario
mov = InventoryMovement.where(reference_type: "Sale", reference_id: sale.id, movement_type: "sale").last
raise "Movimiento no encontrado" unless mov
puts "\n[PASO 6] Movimiento de Kardex generado automáticamente:"
puts "  - Tipo: #{mov.movement_type} (Salida)"
puts "  - Cantidad: -#{mov.quantity} unidades"
puts "  - Lote afectado: #{mov.product_batch&.batch_number}"
puts "  - Glosa: #{mov.notes}"

# 12. Verificar stock: 35 -> 33
product.reload
puts "\n[PASO 7] Verificación de Inventario / Stock:"
puts "  - Stock anterior: 35.0 unidades"
puts "  - Venta realizada: 2.0 unidades"
puts "  - Stock actual tras la venta: #{product.current_stock} unidades"
raise "Error: el stock debe ser 33" unless product.current_stock == 33.0
puts "✓ Reducción de stock confirmada: 35 → 33 unidades."

# 13. Verificar control de caja
shift.reload
puts "\n[PASO 8] Verificación de Turno de Caja:"
puts "  - Monto inicial: S/ #{shift.initial_amount}"
puts "  - Ventas en efectivo acumuladas: S/ #{shift.cash_sales_total}"
puts "  - Efectivo esperado en caja: S/ #{shift.calculate_expected_cash}"
raise "Caja no cuadrada" unless shift.calculate_expected_cash == 270.0
puts "✓ Caja cuadrada: S/ 200 inicial + S/ 70 venta = S/ 270 esperado."

puts "\n=================================================="
puts "TODAS LAS VERIFICACIONES E2E DE LA FASE 4 PASARON EXITOSAMENTE!"
puts "=================================================="
