class CreateProductBatches < ActiveRecord::Migration[7.1]
  def change
    create_table :product_batches do |t|
      t.references :product, null: false, foreign_key: true
      t.string :batch_number, null: false
      t.date :expiration_date
      t.decimal :quantity, precision: 12, scale: 2, default: 0.0, null: false
      t.decimal :cost_per_base_unit, precision: 12, scale: 4, default: 0.0, null: false
      t.boolean :active, default: true, null: false

      t.timestamps
    end

    add_index :product_batches, [:product_id, :batch_number]
    add_index :product_batches, :expiration_date
  end
end
