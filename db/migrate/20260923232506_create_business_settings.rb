class CreateBusinessSettings < ActiveRecord::Migration[7.1]
  def change
    create_table :business_settings do |t|
      t.string :nombre_comercial, null: false, default: "Casa de Productos Naturales Dayan"
      t.string :razon_social
      t.string :ruc
      t.string :direccion
      t.string :telefono
      t.string :correo
      t.string :logo
      t.text :mensaje_ticket

      t.timestamps
    end
  end
end