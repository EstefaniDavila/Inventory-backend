class Product < ApplicationRecord
  belongs_to :category
  belongs_to :brand, optional: true

  has_one_attached :image

  has_many :product_barcodes, dependent: :destroy
  has_many :product_presentations, dependent: :destroy
  has_many :product_batches, dependent: :restrict_with_error
  has_many :inventory_movements, dependent: :restrict_with_error
  has_many :purchase_items, dependent: :restrict_with_error
  has_many :sale_items, dependent: :restrict_with_error

  accepts_nested_attributes_for :product_barcodes, allow_destroy: true, reject_if: :all_blank
  accepts_nested_attributes_for :product_presentations, allow_destroy: true, reject_if: :all_blank

  ALLOWED_IMAGE_TYPES = %w[image/jpeg image/png image/webp].freeze
  MAX_IMAGE_SIZE = 5.megabytes

  validates :name, presence: true
  validates :internal_code, presence: true, uniqueness: { case_sensitive: false }
  validates :public_price, numericality: { greater_than_or_equal_to: 0 }
  validates :cost, numericality: { greater_than_or_equal_to: 0 }
  validates :minimum_stock, numericality: { greater_than_or_equal_to: 0 }
  validates :base_unit, presence: true
  validate :validate_image

  before_validation :generate_internal_code, on: :create

  scope :active, -> { where(active: true) }
  scope :by_category, ->(cat_id) { where(category_id: cat_id) if cat_id.present? }
  scope :by_brand, ->(b_id) { where(brand_id: b_id) if b_id.present? }

  scope :search_query, ->(q) {
    if q.present?
      clean_q = q.to_s.strip
      pattern = "%#{clean_q}%"
      left_joins(:product_barcodes, :product_presentations)
        .where(
          "products.internal_code ILIKE :p OR products.name ILIKE :p OR product_barcodes.barcode ILIKE :p OR product_presentations.barcode ILIKE :p",
          p: pattern
        ).distinct
    end
  }

  def soft_delete
    update(active: false)
  end

  def current_stock
    entries = inventory_movements.where(movement_type: %w[purchase_entry adjustment_in sale_cancellation]).sum(:quantity)
    exits = inventory_movements.where(movement_type: %w[purchase_cancellation adjustment_out sale]).sum(:quantity)
    (entries - exits).to_f
  end

  def stock_status
    st = current_stock
    if st <= 0
      "agotado"
    elsif st <= (minimum_stock || 0)
      "bajo"
    else
      "normal"
    end
  end

  private

  def validate_image
    return unless image.attached?

    if image.blob.byte_size > MAX_IMAGE_SIZE
      errors.add(:image, "no debe superar los 5 MB")
    end

    unless ALLOWED_IMAGE_TYPES.include?(image.blob.content_type)
      errors.add(:image, "debe ser de tipo JPG, PNG o WEBP")
    end
  end

  def generate_internal_code
    return if internal_code.present?

    # Find highest numeric code with PRD- prefix
    last_code = Product.where("internal_code ~ '^PRD-[0-9]+$'")
                       .order(Arel.sql("CAST(SUBSTRING(internal_code FROM 5) AS INTEGER) DESC"))
                       .limit(1)
                       .pluck(:internal_code)
                       .first

    next_number = if last_code.present?
                    last_code.sub("PRD-", "").to_i + 1
                  else
                    1
                  end

    self.internal_code = sprintf("PRD-%06d", next_number)
  end
end
