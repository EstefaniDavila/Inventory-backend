class CashShift < ApplicationRecord
  STATUSES = %w[open closed].freeze

  belongs_to :user
  has_many :sales, dependent: :restrict_with_error

  validates :status, inclusion: { in: STATUSES }
  validates :opened_at, presence: true
  validates :initial_amount, numericality: { greater_than_or_equal_to: 0 }

  scope :open_shifts, -> { where(status: "open") }
  scope :closed_shifts, -> { where(status: "closed") }

  def self.current_for(user = nil)
    rel = open_shifts.order(opened_at: :desc)
    rel = rel.where(user_id: user.id) if user.present?
    rel.first
  end

  def cash_sales_total
    sales.where(status: "completed")
         .joins(:sale_payments)
         .where(sale_payments: { payment_method: "cash" })
         .sum("sale_payments.amount")
  end

  def yape_plin_sales_total
    sales.where(status: "completed")
         .joins(:sale_payments)
         .where(sale_payments: { payment_method: "yape_plin" })
         .sum("sale_payments.amount")
  end

  def card_sales_total
    sales.where(status: "completed")
         .joins(:sale_payments)
         .where(sale_payments: { payment_method: "card" })
         .sum("sale_payments.amount")
  end

  def total_sales
    sales.where(status: "completed").sum(:total)
  end

  def calculate_expected_cash
    (initial_amount || 0).to_d + cash_sales_total.to_d
  end

  def close!(counted_cash, closing_notes = nil)
    raise StandardError, "La caja ya se encuentra cerrada." if status == "closed"

    expected = calculate_expected_cash
    diff = counted_cash.to_d - expected

    update!(
      status: "closed",
      closed_at: Time.current,
      expected_cash_amount: expected,
      counted_cash_amount: counted_cash.to_d,
      difference: diff,
      notes: [notes, closing_notes].compact.reject(&:blank?).join("\n")
    )
  end
end
