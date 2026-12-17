class SalePayment < ApplicationRecord
  PAYMENT_METHODS = %w[cash yape_plin card].freeze

  belongs_to :sale

  validates :payment_method, inclusion: { in: PAYMENT_METHODS }
  validates :amount, numericality: { greater_than: 0 }
end
