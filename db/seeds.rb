# frozen_string_literal: true

puts "== Semilla de Producción / Base Limpia: Casa de Productos Naturales Dayan =="

# 1. Configuración Real del Negocio
setting = BusinessSetting.find_or_initialize_by(id: 1)
setting.nombre_comercial = "Casa de Productos Naturales Dayan"
setting.save!
puts "✓ Configuración del Negocio lista: #{setting.nombre_comercial}"

# 2. Administrador Principal del Sistema
admin_email = ENV.fetch("ADMIN_EMAIL", "admin@casadeproductosnaturalesdayan.com").to_s.strip.downcase
admin_password = ENV["ADMIN_PASSWORD"].presence || "AdminDayan2026!Seguro"

admin = User.find_or_initialize_by(email: admin_email)
admin.name = "Administrador"
admin.password = admin_password
admin.password_confirmation = admin_password
admin.role = "admin"
admin.save!
puts "✓ Usuario Administrador listo: #{admin.email}"

# NOTA: No se crean productos, categorías, marcas, proveedores, compras, ventas ni stock ficticios.
# La base de datos queda limpia y lista para registrar los datos reales del negocio.
puts "== Base de datos limpia y lista para producción (0 productos, 0 compras, 0 ventas, 0 turnos) =="
