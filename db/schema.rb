# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[7.1].define(version: 2026_12_18_054000) do
  create_schema "auth"
  create_schema "extensions"
  create_schema "graphql"
  create_schema "graphql_public"
  create_schema "pgbouncer"
  create_schema "realtime"
  create_schema "storage"
  create_schema "vault"

  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_stat_statements"
  enable_extension "pgcrypto"
  enable_extension "plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "brands", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_brands_on_name", unique: true
  end

  create_table "business_settings", force: :cascade do |t|
    t.string "nombre_comercial", default: "Casa de Productos Naturales Dayan", null: false
    t.string "razon_social"
    t.string "ruc"
    t.string "direccion"
    t.string "telefono"
    t.string "correo"
    t.string "logo"
    t.text "mensaje_ticket"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
  end

  create_table "cash_shifts", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "status", default: "open", null: false
    t.datetime "opened_at", null: false
    t.datetime "closed_at"
    t.decimal "initial_amount", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "expected_cash_amount", precision: 12, scale: 2, default: "0.0"
    t.decimal "counted_cash_amount", precision: 12, scale: 2, default: "0.0"
    t.decimal "difference", precision: 12, scale: 2, default: "0.0"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["user_id", "status"], name: "index_cash_shifts_on_user_id_and_status"
    t.index ["user_id"], name: "index_cash_shifts_on_user_id"
  end

  create_table "categories", force: :cascade do |t|
    t.string "name", null: false
    t.text "description"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_categories_on_name", unique: true
  end

  create_table "companies", force: :cascade do |t|
    t.string "ruc", null: false
    t.string "business_name", null: false
    t.string "trade_name"
    t.string "contact_name"
    t.string "phone"
    t.string "email"
    t.string "address"
    t.boolean "is_supplier", default: true, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["is_supplier", "active"], name: "index_companies_on_is_supplier_and_active"
    t.index ["ruc"], name: "index_companies_on_ruc", unique: true
  end

  create_table "expenses", force: :cascade do |t|
    t.string "description", null: false
    t.string "category", default: "Otros", null: false
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.date "expense_date", null: false
    t.string "payment_method", default: "cash", null: false
    t.text "notes"
    t.bigint "user_id", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["active", "expense_date"], name: "index_expenses_on_active_and_expense_date"
    t.index ["expense_date"], name: "index_expenses_on_expense_date"
    t.index ["user_id"], name: "index_expenses_on_user_id"
  end

  create_table "inventory_movements", force: :cascade do |t|
    t.bigint "product_id", null: false
    t.bigint "product_batch_id"
    t.string "movement_type", null: false
    t.decimal "quantity", precision: 12, scale: 2, null: false
    t.decimal "unit_cost", precision: 12, scale: 4, default: "0.0", null: false
    t.string "reference_type"
    t.bigint "reference_id"
    t.text "notes"
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["movement_type"], name: "index_inventory_movements_on_movement_type"
    t.index ["product_batch_id"], name: "index_inventory_movements_on_product_batch_id"
    t.index ["product_id", "created_at"], name: "index_inventory_movements_on_product_id_and_created_at"
    t.index ["product_id"], name: "index_inventory_movements_on_product_id"
    t.index ["reference_type", "reference_id"], name: "index_inventory_movements_on_reference_type_and_reference_id"
    t.index ["user_id"], name: "index_inventory_movements_on_user_id"
  end

  create_table "product_barcodes", force: :cascade do |t|
    t.bigint "product_id", null: false
    t.string "barcode", null: false
    t.string "barcode_type", default: "OTHER", null: false
    t.boolean "is_primary", default: false, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["barcode"], name: "index_product_barcodes_on_barcode", unique: true
    t.index ["product_id"], name: "index_product_barcodes_on_product_id"
  end

  create_table "product_batches", force: :cascade do |t|
    t.bigint "product_id", null: false
    t.string "batch_number", null: false
    t.date "expiration_date"
    t.decimal "quantity", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "cost_per_base_unit", precision: 12, scale: 4, default: "0.0", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expiration_date"], name: "index_product_batches_on_expiration_date"
    t.index ["product_id", "batch_number"], name: "index_product_batches_on_product_id_and_batch_number"
    t.index ["product_id"], name: "index_product_batches_on_product_id"
  end

  create_table "product_presentations", force: :cascade do |t|
    t.bigint "product_id", null: false
    t.string "name", null: false
    t.decimal "quantity_in_base_units", precision: 10, scale: 2, default: "1.0", null: false
    t.decimal "price", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "cost", precision: 10, scale: 2, default: "0.0", null: false
    t.string "barcode"
    t.boolean "can_be_sold", default: true, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["barcode"], name: "index_product_presentations_on_barcode"
    t.index ["product_id"], name: "index_product_presentations_on_product_id"
  end

  create_table "products", force: :cascade do |t|
    t.bigint "category_id", null: false
    t.bigint "brand_id"
    t.string "internal_code", null: false
    t.string "name", null: false
    t.text "description"
    t.string "base_unit", default: "unidad", null: false
    t.decimal "public_price", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "cost", precision: 10, scale: 2, default: "0.0", null: false
    t.integer "minimum_stock", default: 0, null: false
    t.boolean "tracks_expiration", default: false, null: false
    t.boolean "allows_fractional_sale", default: false, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["brand_id"], name: "index_products_on_brand_id"
    t.index ["category_id"], name: "index_products_on_category_id"
    t.index ["internal_code"], name: "index_products_on_internal_code", unique: true
    t.index ["name"], name: "index_products_on_name"
  end

  create_table "purchase_items", force: :cascade do |t|
    t.bigint "purchase_id", null: false
    t.bigint "product_id", null: false
    t.bigint "product_presentation_id", null: false
    t.decimal "quantity", precision: 12, scale: 2, null: false
    t.decimal "base_quantity", precision: 12, scale: 2, null: false
    t.decimal "unit_cost", precision: 12, scale: 2, null: false
    t.decimal "subtotal", precision: 12, scale: 2, null: false
    t.decimal "cost_per_base_unit", precision: 12, scale: 4, default: "0.0", null: false
    t.string "batch_number"
    t.date "expiration_date"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["product_id"], name: "index_purchase_items_on_product_id"
    t.index ["product_presentation_id"], name: "index_purchase_items_on_product_presentation_id"
    t.index ["purchase_id"], name: "index_purchase_items_on_purchase_id"
  end

  create_table "purchases", force: :cascade do |t|
    t.bigint "company_id", null: false
    t.bigint "user_id", null: false
    t.string "document_type", default: "factura", null: false
    t.string "series"
    t.string "number"
    t.date "purchase_date", null: false
    t.decimal "subtotal", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "discount", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "total", precision: 12, scale: 2, default: "0.0", null: false
    t.text "notes"
    t.string "status", default: "draft", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["company_id", "status"], name: "index_purchases_on_company_id_and_status"
    t.index ["company_id"], name: "index_purchases_on_company_id"
    t.index ["purchase_date"], name: "index_purchases_on_purchase_date"
    t.index ["status"], name: "index_purchases_on_status"
    t.index ["user_id"], name: "index_purchases_on_user_id"
  end

  create_table "sale_items", force: :cascade do |t|
    t.bigint "sale_id", null: false
    t.bigint "product_id", null: false
    t.bigint "product_presentation_id"
    t.bigint "product_batch_id"
    t.decimal "quantity", precision: 12, scale: 2, null: false
    t.decimal "base_quantity", precision: 12, scale: 2, null: false
    t.decimal "unit_price", precision: 12, scale: 2, null: false
    t.decimal "subtotal", precision: 12, scale: 2, null: false
    t.decimal "discount", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "total", precision: 12, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["product_batch_id"], name: "index_sale_items_on_product_batch_id"
    t.index ["product_id"], name: "index_sale_items_on_product_id"
    t.index ["product_presentation_id"], name: "index_sale_items_on_product_presentation_id"
    t.index ["sale_id"], name: "index_sale_items_on_sale_id"
  end

  create_table "sale_payments", force: :cascade do |t|
    t.bigint "sale_id", null: false
    t.string "payment_method", null: false
    t.decimal "amount", precision: 12, scale: 2, null: false
    t.decimal "amount_tendered", precision: 12, scale: 2
    t.decimal "change_amount", precision: 12, scale: 2
    t.string "reference"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sale_id", "payment_method"], name: "index_sale_payments_on_sale_id_and_payment_method"
    t.index ["sale_id"], name: "index_sale_payments_on_sale_id"
  end

  create_table "sales", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "cash_shift_id"
    t.string "customer_name", default: "Consumidor Final", null: false
    t.string "customer_document"
    t.string "sale_number", null: false
    t.string "document_type", default: "boleta", null: false
    t.string "series", default: "B001", null: false
    t.string "number", null: false
    t.decimal "subtotal", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "discount", precision: 12, scale: 2, default: "0.0", null: false
    t.decimal "total", precision: 12, scale: 2, default: "0.0", null: false
    t.string "status", default: "completed", null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cash_shift_id"], name: "index_sales_on_cash_shift_id"
    t.index ["created_at"], name: "index_sales_on_created_at"
    t.index ["sale_number"], name: "index_sales_on_sale_number", unique: true
    t.index ["series", "number"], name: "index_sales_on_series_and_number", unique: true
    t.index ["status"], name: "index_sales_on_status"
    t.index ["user_id"], name: "index_sales_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.string "role", default: "admin", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "cash_shifts", "users"
  add_foreign_key "expenses", "users"
  add_foreign_key "inventory_movements", "product_batches"
  add_foreign_key "inventory_movements", "products"
  add_foreign_key "inventory_movements", "users"
  add_foreign_key "product_barcodes", "products"
  add_foreign_key "product_batches", "products"
  add_foreign_key "product_presentations", "products"
  add_foreign_key "products", "brands"
  add_foreign_key "products", "categories"
  add_foreign_key "purchase_items", "product_presentations"
  add_foreign_key "purchase_items", "products"
  add_foreign_key "purchase_items", "purchases"
  add_foreign_key "purchases", "companies"
  add_foreign_key "purchases", "users"
  add_foreign_key "sale_items", "product_batches"
  add_foreign_key "sale_items", "product_presentations"
  add_foreign_key "sale_items", "products"
  add_foreign_key "sale_items", "sales"
  add_foreign_key "sale_payments", "sales"
  add_foreign_key "sales", "cash_shifts"
  add_foreign_key "sales", "users"
end
