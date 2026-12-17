class CreatePosAndSales < ActiveRecord::Migration[7.1]
  def change
    create_table :cash_shifts do |t|
      t.references :user, null: false, foreign_key: true
      t.string :status, null: false, default: "open"
      t.datetime :opened_at, null: false
      t.datetime :closed_at
      t.decimal :initial_amount, precision: 12, scale: 2, default: "0.0", null: false
      t.decimal :expected_cash_amount, precision: 12, scale: 2, default: "0.0"
      t.decimal :counted_cash_amount, precision: 12, scale: 2, default: "0.0"
      t.decimal :difference, precision: 12, scale: 2, default: "0.0"
      t.text :notes

      t.timestamps
    end
    add_index :cash_shifts, [:user_id, :status]

    create_table :sales do |t|
      t.references :user, null: false, foreign_key: true
      t.references :cash_shift, foreign_key: true
      t.string :customer_name, default: "Consumidor Final", null: false
      t.string :customer_document
      t.string :sale_number, null: false
      t.string :document_type, default: "boleta", null: false
      t.string :series, default: "B001", null: false
      t.string :number, null: false
      t.decimal :subtotal, precision: 12, scale: 2, default: "0.0", null: false
      t.decimal :discount, precision: 12, scale: 2, default: "0.0", null: false
      t.decimal :total, precision: 12, scale: 2, default: "0.0", null: false
      t.string :status, default: "completed", null: false
      t.text :notes

      t.timestamps
    end
    add_index :sales, :sale_number, unique: true
    add_index :sales, [:series, :number], unique: true
    add_index :sales, :status
    add_index :sales, :created_at

    create_table :sale_items do |t|
      t.references :sale, null: false, foreign_key: true
      t.references :product, null: false, foreign_key: true
      t.references :product_presentation, foreign_key: true
      t.references :product_batch, foreign_key: true
      t.decimal :quantity, precision: 12, scale: 2, null: false
      t.decimal :base_quantity, precision: 12, scale: 2, null: false
      t.decimal :unit_price, precision: 12, scale: 2, null: false
      t.decimal :subtotal, precision: 12, scale: 2, null: false
      t.decimal :discount, precision: 12, scale: 2, default: "0.0", null: false
      t.decimal :total, precision: 12, scale: 2, null: false

      t.timestamps
    end

    create_table :sale_payments do |t|
      t.references :sale, null: false, foreign_key: true
      t.string :payment_method, null: false
      t.decimal :amount, precision: 12, scale: 2, null: false
      t.decimal :amount_tendered, precision: 12, scale: 2
      t.decimal :change_amount, precision: 12, scale: 2
      t.string :reference

      t.timestamps
    end
    add_index :sale_payments, [:sale_id, :payment_method]
  end
end
