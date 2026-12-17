class Category < ApplicationRecord
  has_many :products, dependent: :restrict_with_error

  validates :name, presence: true, uniqueness: { case_sensitive: false }

  scope :active, -> { where(active: true) }
  scope :search, ->(query) { where("name ILIKE :q OR description ILIKE :q", q: "%#{query}%") if query.present? }

  def soft_delete
    update(active: false)
  end

  def products_count
    products.count
  end
end