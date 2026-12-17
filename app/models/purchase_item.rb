class PurchaseItem < ApplicationRecord
  belongs_to :purchase
  belongs_to :product
  belongs_to :product_presentation

  before_validation :calculate_totals_and_units

  validates :quantity, numericality: { greater_than: 0 }
  validates :unit_cost, numericality: { greater_than_or_equal_to: 0 }
  validates :base_quantity, numericality: { greater_than: 0 }
  validates :subtotal, numericality: { greater_than_or_equal_to: 0 }
  validates :batch_number, presence: true, if: :tracks_expiration?
  validates :expiration_date, presence: true, if: :tracks_expiration?

  def tracks_expiration?
    product&.tracks_expiration == true
  end

  private

  def calculate_totals_and_units
    return unless product_presentation && quantity && unit_cost

    presentation_units = product_presentation.quantity_in_base_units.to_d
    self.base_quantity = quantity.to_d * presentation_units
    self.cost_per_base_unit = presentation_units > 0 ? (unit_cost.to_d / presentation_units).round(4) : unit_cost.to_d
    self.subtotal = (quantity.to_d * unit_cost.to_d).round(2)
  end
end
