class CreateInventoryMovements < ActiveRecord::Migration[7.1]
  def change
    create_table :inventory_movements do |t|
      t.references :product, null: false, foreign_key: true
      t.references :product_batch, null: true, foreign_key: true
      t.string :movement_type, null: false
      t.decimal :quantity, precision: 12, scale: 2, null: false
      t.decimal :unit_cost, precision: 12, scale: 4, default: 0.0, null: false
      t.string :reference_type
      t.bigint :reference_id
      t.text :notes
      t.references :user, null: false, foreign_key: true

      t.timestamps
    end

    add_index :inventory_movements, [:product_id, :created_at]
    add_index :inventory_movements, [:reference_type, :reference_id]
    add_index :inventory_movements, :movement_type
  end
end
