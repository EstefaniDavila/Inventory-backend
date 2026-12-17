class InventoryMovement < ApplicationRecord
  MOVEMENT_TYPES = %w[purchase_entry purchase_cancellation adjustment_in adjustment_out sale sale_cancellation].freeze

  belongs_to :product
  belongs_to :product_batch, optional: true
  belongs_to :user

  validates :movement_type, inclusion: { in: MOVEMENT_TYPES }
  validates :quantity, numericality: { greater_than: 0 }
  validates :unit_cost, numericality: { greater_than_or_equal_to: 0 }

  scope :entry_movements, -> { where(movement_type: %w[purchase_entry adjustment_in sale_cancellation]) }
  scope :exit_movements, -> { where(movement_type: %w[purchase_cancellation adjustment_out sale]) }
  scope :by_product, ->(prod_id) { where(product_id: prod_id) if prod_id.present? }
  scope :by_batch, ->(batch_id) { where(product_batch_id: batch_id) if batch_id.present? }
  scope :by_movement_type, ->(type) { where(movement_type: type) if type.present? }
  scope :date_range, ->(from, to) {
    rel = all
    rel = rel.where("created_at >= ?", from.to_date.beginning_of_day) if from.present?
    rel = rel.where("created_at <= ?", to.to_date.end_of_day) if to.present?
    rel
  }

  def entry?
    %w[purchase_entry adjustment_in sale_cancellation].include?(movement_type)
  end

  def exit?
    %w[purchase_cancellation adjustment_out sale].include?(movement_type)
  end
end
