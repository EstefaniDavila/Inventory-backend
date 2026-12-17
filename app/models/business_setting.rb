class BusinessSetting < ApplicationRecord
  validates :nombre_comercial, presence: true

  def self.current
    first_or_create!(
      nombre_comercial: "Casa de Productos Naturales Dayan"
    )
  end
end