class CreatePurchaseItems < ActiveRecord::Migration[7.1]
  def change
    create_table :purchase_items do |t|
      t.references :purchase, null: false, foreign_key: true
      t.references :product, null: false, foreign_key: true
      t.references :product_presentation, null: false, foreign_key: true
      t.decimal :quantity, precision: 12, scale: 2, null: false
      t.decimal :base_quantity, precision: 12, scale: 2, null: false
      t.decimal :unit_cost, precision: 12, scale: 2, null: false
      t.decimal :subtotal, precision: 12, scale: 2, null: false
      t.decimal :cost_per_base_unit, precision: 12, scale: 4, default: 0.0, null: false
      t.string :batch_number
      t.date :expiration_date

      t.timestamps
    end
  end
end
