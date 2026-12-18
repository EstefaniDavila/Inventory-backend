class Expense < ApplicationRecord
  belongs_to :user

  PAYMENT_METHODS = %w[cash yape_plin card transfer].freeze

  validates :description, presence: true
  validates :category, presence: true
  validates :amount, numericality: { greater_than: 0 }
  validates :expense_date, presence: true
  validates :payment_method, inclusion: { in: PAYMENT_METHODS }

  scope :active, -> { where(active: true) }
  scope :by_date_range, ->(from_date, to_date) {
    rel = all
    rel = rel.where("expense_date >= ?", from_date) if from_date.present?
    rel = rel.where("expense_date <= ?", to_date) if to_date.present?
    rel
  }
end
