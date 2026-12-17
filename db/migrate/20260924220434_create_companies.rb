class CreateCompanies < ActiveRecord::Migration[7.1]
  def change
    create_table :companies do |t|
      t.string :ruc, null: false
      t.string :business_name, null: false
      t.string :trade_name
      t.string :contact_name
      t.string :phone
      t.string :email
      t.string :address
      t.boolean :is_supplier, default: true, null: false
      t.boolean :active, default: true, null: false

      t.timestamps
    end

    add_index :companies, :ruc, unique: true
    add_index :companies, [:is_supplier, :active]
  end
end
