# Casa de Productos Naturales Dayan (DAYAN) - Backend API

Sistema de Control de Inventario y Gestión Comercial desarrollado para **Casa de Productos Naturales Dayan**.

## 🛠️ Stack Tecnológico
- **Lenguaje**: Ruby 3.3.3
- **Framework**: Ruby on Rails 7.1.6 (Modo API)
- **Base de Datos**: PostgreSQL 16
- **Autenticación**: JWT (JSON Web Tokens) con BCrypt
- **Testing**: Minitest (Suite con 72 pruebas automatizadas al 100%)

---

## 👤 Modelo de Acceso y Usuarios
- Todos los usuarios poseen acceso con rol **Administrador** (`role: "admin"`).
- Usuario principal configurado:
  - **Email**: `admin@casadeproductosnaturalesdayan.com`
  - **Password**: `password123`

---

## 📦 FASE 2: Catálogo Maestro de Productos
- **Tablas**: `categories`, `brands`, `products`, `product_barcodes`, `product_presentations`.
- **Generación de Código Interno**: Secuencial automático `PRD-XXXXXX`.
- **Unidad Base**: Definida en `products.base_unit` (ej: cápsula, frasco, sobre).
- **Presentaciones**: Equivalencia en unidades base (`quantity_in_base_units`).

---

## 🏭 FASE 3: Proveedores, Compras, Lotes e Inventario

### 1. Tablas y Entidades
- **`companies`**: Empresas proveedoras (`is_supplier: true`), RUC único, razón social, nombre comercial, contacto, teléfono, correo, dirección y soft delete (`active: false`).
- **`purchases`**: Documentos de compra a proveedores (factura, boleta, ticket, otro) con serie, número, fecha, subtotal, descuento, total y estados controlados (`draft`, `confirmed`, `cancelled`).
- **`purchase_items`**: Líneas de compra vinculadas a la presentación del producto, registrando cantidad comprada, costo de la presentación, conversión automática a unidades base, costo por unidad base, número de lote y fecha de vencimiento.
- **`product_batches`**: Lotes de productos (`batch_number`, `expiration_date`, `quantity` en unidad base, `cost_per_base_unit`, `active`). Acumula cantidades de compras sucesivas del mismo lote y producto.
- **`inventory_movements`**: Kardex físico del sistema con tipos de movimiento:
  - `purchase_entry`: Entrada por confirmación de compra (+).
  - `purchase_cancellation`: Salida por anulación de compra (-).
  - `adjustment_in`: Entrada por ajuste manual (+).
  - `adjustment_out`: Salida por ajuste manual (-).

### 2. Regla Fundamental de Inventario (Unidad Base)
- Todo el inventario se gestiona estrictamente en la **UNIDAD BASE** del producto.
- Cálculo de conversión en el backend (fuente única de verdad):
  $$\text{base\_quantity} = \text{quantity} \times \text{presentation.quantity\_in\_base\_units}$$
  $$\text{cost\_per\_base\_unit} = \frac{\text{unit\_cost}}{\text{presentation.quantity\_in\_base\_units}}$$
- El stock actual se calcula a partir de los movimientos del Kardex:
  $$\text{stock} = \sum(\text{entradas}) - \sum(\text{salidas})$$

### 3. Flujo de Confirmación de Compra
- Ejecutado en una transacción atómica de base de datos (`ActiveRecord::Base.transaction`).
- Valida que la compra esté en estado `draft` y cuente con productos válidos.
- Si el producto controla vencimiento (`tracks_expiration: true`), exige lote y fecha de vencimiento válidos.
- Crea o actualiza acumulativamente el lote en `product_batches`.
- Genera el movimiento `purchase_entry` en `inventory_movements`.
- Actualiza el estado a `confirmed`.
- Si cualquier paso falla, se realiza `ROLLBACK` completo.

### 4. Flujo de Cancelación / Anulación de Compra
- No se eliminan compras confirmadas (se preserva la trazabilidad histórica).
- Valida que la anulación no genere stock negativo en el producto ni en el lote. Si el stock disponible es insuficiente, bloquea la operación.
- Genera movimientos inversos de tipo `purchase_cancellation` en `inventory_movements`.
- Reduce la cantidad en el lote correspondiente.
- Actualiza el estado a `cancelled` registrando el usuario, fecha y motivo de anulación.

### 5. Ajustes Manuales de Inventario
- Endpoint: `POST /api/v1/inventory/adjustments`.
- Tipos: `adjustment_in` y `adjustment_out`.
- Motivo obligatorio (conteo físico, producto dañado, merma, error de registro).
- Valida suficiencia de stock en salidas para evitar stock negativo accidental.

---

## 🚀 Endpoints de la API

### Autenticación y Negocio
- `GET /api/v1/health`
- `GET /api/v1/business_setting`
- `POST /api/v1/auth/login`
- `GET /api/v1/auth/me`
- `DELETE /api/v1/auth/logout`

### Catálogo (Fase 2)
- `resources :categories`
- `resources :brands`
- `resources :products`
- `GET /api/v1/products/barcode/:barcode`

### Proveedores y Compras (Fase 3)
- `GET /api/v1/companies` (Filtros: `search`, `active`)
- `GET /api/v1/companies/:id`
- `POST /api/v1/companies`
- `PATCH /api/v1/companies/:id`
- `DELETE /api/v1/companies/:id` (Soft delete)
- `GET /api/v1/purchases` (Filtros: `search`, `status`, `date_from`, `date_to`)
- `GET /api/v1/purchases/:id`
- `POST /api/v1/purchases` (Crea compra borrador)
- `PATCH /api/v1/purchases/:id` (Edita borrador)
- `DELETE /api/v1/purchases/:id` (Elimina únicamente borradores)
- `POST /api/v1/purchases/:id/confirm` (Transacción atómica de confirmación)
- `POST /api/v1/purchases/:id/cancel` (Anulación atómica con reversión de Kardex)

### Inventario y Kardex (Fase 3)
- `GET /api/v1/inventory` (Stock actual, estado del stock, filtros)
- `GET /api/v1/inventory/low_stock` (Productos con stock $\le$ stock mínimo)
- `GET /api/v1/inventory/expired` (Lotes vencidos con stock disponible)
- `GET /api/v1/inventory/expiring?days=30` (Lotes por vencer en ventana de días)
- `GET /api/v1/inventory/batches` (Consulta de lotes por producto)
- `GET /api/v1/inventory/movements` (Kardex físico con saldo acumulado)
- `POST /api/v1/inventory/adjustments` (Ajustes manuales con motivo)
