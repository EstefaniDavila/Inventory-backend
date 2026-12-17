class ProductBatch < ApplicationRecord
  belongs_to :product
  has_many :inventory_movements, dependent: :restrict_with_error
  has_many :sale_items, dependent: :restrict_with_error

  validates :batch_number, presence: true
  validates :quantity, numericality: { greater_than_or_equal_to: 0 }
  validates :cost_per_base_unit, numericality: { greater_than_or_equal_to: 0 }

  scope :active, -> { where(active: true) }
  scope :with_stock, -> { where("quantity > 0") }
  scope :expired, -> { where("expiration_date IS NOT NULL AND expiration_date < ?", Date.current) }
  scope :expiring_in, ->(days) {
    where("expiration_date IS NOT NULL AND expiration_date >= ? AND expiration_date <= ?", Date.current, Date.current + days.to_i.days)
  }

  def days_until_expiration
    return nil unless expiration_date

    (expiration_date - Date.current).to_i
  end

  def status
    if quantity <= 0
      "Sin stock"
    elsif expiration_date && expiration_date < Date.current
      "Vencido"
    elsif expiration_date && expiration_date <= (Date.current + 30.days)
      "Próximo a vencer"
    else
      "Vigente"
    end
  end
end
