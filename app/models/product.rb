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

  ENTRY_TYPES = %w[purchase_entry adjustment_in sale_cancellation].freeze
  EXIT_TYPES = %w[purchase_cancellation adjustment_out sale].freeze

  scope :active, -> { where(active: true) }
  scope :by_category, ->(cat_id) { where(category_id: cat_id) if cat_id.present? }
  scope :by_brand, ->(b_id) { where(brand_id: b_id) if b_id.present? }

  scope :search_query, ->(q) {
    if q.present?
      tokens = q.to_s.strip.split(/\s+/).reject(&:blank?)
      if tokens.any?
        rel = left_joins(:category, :brand, :product_barcodes, :product_presentations)
        tokens.each_with_index do |tok, idx|
          key = :"p_#{idx}"
          rel = rel.where(
            "products.internal_code ILIKE :#{key} OR products.name ILIKE :#{key} OR COALESCE(products.description, '') ILIKE :#{key} OR COALESCE(categories.name, '') ILIKE :#{key} OR COALESCE(brands.name, '') ILIKE :#{key} OR COALESCE(product_barcodes.barcode, '') ILIKE :#{key} OR COALESCE(product_presentations.barcode, '') ILIKE :#{key}",
            key => "%#{tok}%"
          )
        end
        rel.distinct
      end
    end
  }

  def self.stock_map_for(product_ids)
    ids = Array(product_ids).uniq
    return {} if ids.empty?

    sums = InventoryMovement.where(product_id: ids)
                            .group(:product_id, :movement_type)
                            .sum(:quantity)

    result = Hash.new(0.0)
    sums.each do |(prod_id, m_type), qty|
      val = qty.to_f
      if ENTRY_TYPES.include?(m_type)
        result[prod_id] += val
      elsif EXIT_TYPES.include?(m_type)
        result[prod_id] -= val
      end
    end
    result
  end

  def self.stock_status_for(stock, minimum_stock)
    st = stock.to_f
    min = (minimum_stock || 0).to_f
    if st <= 0
      "agotado"
    elsif st <= min
      "bajo"
    else
      "normal"
    end
  end

  def soft_delete
    update(active: false)
  end

  def current_stock
    entries = inventory_movements.where(movement_type: ENTRY_TYPES).sum(:quantity)
    exits = inventory_movements.where(movement_type: EXIT_TYPES).sum(:quantity)
    (entries - exits).to_f
  end

  def stock_status
    self.class.stock_status_for(current_stock, minimum_stock)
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
