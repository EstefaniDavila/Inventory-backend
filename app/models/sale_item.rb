class SaleItem < ApplicationRecord
  belongs_to :sale
  belongs_to :product
  belongs_to :product_presentation, optional: true
  belongs_to :product_batch, optional: true

  validates :quantity, numericality: { greater_than: 0 }
  validates :base_quantity, numericality: { greater_than: 0 }
  validates :unit_price, numericality: { greater_than_or_equal_to: 0 }
  validates :subtotal, numericality: { greater_than_or_equal_to: 0 }
  validates :total, numericality: { greater_than_or_equal_to: 0 }
end
