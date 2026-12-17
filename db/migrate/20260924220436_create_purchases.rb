class CreatePurchases < ActiveRecord::Migration[7.1]
  def change
    create_table :purchases do |t|
      t.references :company, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :document_type, default: 'factura', null: false
      t.string :series
      t.string :number
      t.date :purchase_date, null: false
      t.decimal :subtotal, precision: 12, scale: 2, default: 0.0, null: false
      t.decimal :discount, precision: 12, scale: 2, default: 0.0, null: false
      t.decimal :total, precision: 12, scale: 2, default: 0.0, null: false
      t.text :notes
      t.string :status, default: 'draft', null: false

      t.timestamps
    end

    add_index :purchases, :purchase_date
    add_index :purchases, :status
    add_index :purchases, [:company_id, :status]
  end
end
