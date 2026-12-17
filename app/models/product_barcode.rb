class ProductBarcode < ApplicationRecord
  belongs_to :product

  BARCODE_TYPES = %w[EAN-13 EAN-8 UPC CODE-128 INTERNAL OTHER].freeze

  validates :barcode, presence: true
  validate :unique_barcode_globally
  validates :barcode_type, inclusion: { in: BARCODE_TYPES }, allow_blank: true

  before_save :ensure_single_primary

  private

  def unique_barcode_globally
    return if barcode.blank?
    clean_code = barcode.to_s.strip.downcase

    # 1. Verificar otros códigos de producto
    scope = ProductBarcode.where("LOWER(barcode) = ?", clean_code)
    scope = scope.where.not(id: id) if id.present?
    existing_pb = scope.includes(:product).first
    if existing_pb
      prod_name = existing_pb.product&.name || "otro producto"
      errors.add(:barcode, "ya está asociado al producto #{prod_name}")
      return
    end

    # 2. Verificar códigos de presentaciones
    existing_pres = ProductPresentation.includes(:product).where("LOWER(barcode) = ?", clean_code).first
    if existing_pres
      prod_name = existing_pres.product&.name || "otro producto"
      errors.add(:barcode, "ya está asociado a la presentación '#{existing_pres.name}' del producto #{prod_name}")
    end
  end

  def ensure_single_primary
    if is_primary && product_id
      ProductBarcode.where(product_id: product_id).where.not(id: id).update_all(is_primary: false)
    end
  end
end
