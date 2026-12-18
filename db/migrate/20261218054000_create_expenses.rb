class CreateExpenses < ActiveRecord::Migration[7.1]
  def change
    create_table :expenses do |t|
      t.string :description, null: false
      t.string :category, null: false, default: "Otros"
      t.decimal :amount, precision: 12, scale: 2, null: false
      t.date :expense_date, null: false
      t.string :payment_method, null: false, default: "cash"
      t.text :notes
      t.references :user, null: false, foreign_key: true
      t.boolean :active, null: false, default: true

      t.timestamps
    end

    add_index :expenses, :expense_date
    add_index :expenses, [ :active, :expense_date ]
  end
end
