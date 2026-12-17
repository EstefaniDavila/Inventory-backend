class Company < ApplicationRecord
  has_many :purchases, dependent: :restrict_with_error

  validates :business_name, presence: true
  validates :ruc, presence: true, if: :is_supplier?
  validates :ruc, uniqueness: { case_sensitive: false }, allow_blank: true

  scope :suppliers, -> { where(is_supplier: true) }
  scope :active, -> { where(active: true) }

  scope :search_query, ->(q) {
    if q.present?
      pattern = "%#{q.to_s.strip}%"
      where("ruc ILIKE :p OR business_name ILIKE :p OR trade_name ILIKE :p OR contact_name ILIKE :p", p: pattern)
    end
  }

  def soft_delete
    update(active: false)
  end
end
