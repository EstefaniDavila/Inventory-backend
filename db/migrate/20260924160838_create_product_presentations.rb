class CreateProductPresentations < ActiveRecord::Migration[7.1]
  def change
    create_table :product_presentations do |t|
      t.references :product, null: false, foreign_key: true
      t.string :name, null: false
      t.decimal :quantity_in_base_units, precision: 10, scale: 2, default: 1.0, null: false
      t.decimal :price, precision: 10, scale: 2, default: 0.0, null: false
      t.decimal :cost, precision: 10, scale: 2, default: 0.0, null: false
      t.string :barcode
      t.boolean :can_be_sold, default: true, null: false
      t.boolean :active, default: true, null: false

      t.timestamps
    end
    add_index :product_presentations, :barcode
  end
end