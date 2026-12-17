class CreateProductBarcodes < ActiveRecord::Migration[7.1]
  def change
    create_table :product_barcodes do |t|
      t.references :product, null: false, foreign_key: true
      t.string :barcode, null: false
      t.string :barcode_type, default: "OTHER", null: false
      t.boolean :is_primary, default: false, null: false
      t.boolean :active, default: true, null: false

      t.timestamps
    end
    add_index :product_barcodes, :barcode, unique: true
  end
end