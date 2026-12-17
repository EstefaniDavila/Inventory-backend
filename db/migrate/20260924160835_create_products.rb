class CreateProducts < ActiveRecord::Migration[7.1]
  def change
    create_table :products do |t|
      t.references :category, null: false, foreign_key: true
      t.references :brand, null: true, foreign_key: true
      t.string :internal_code, null: false
      t.string :name, null: false
      t.text :description
      t.string :base_unit, null: false, default: "unidad"
      t.decimal :public_price, precision: 10, scale: 2, default: 0.0, null: false
      t.decimal :cost, precision: 10, scale: 2, default: 0.0, null: false
      t.integer :minimum_stock, default: 0, null: false
      t.boolean :tracks_expiration, default: false, null: false
      t.boolean :allows_fractional_sale, default: false, null: false
      t.boolean :active, default: true, null: false

      t.timestamps
    end
    add_index :products, :internal_code, unique: true
    add_index :products, :name
  end
end