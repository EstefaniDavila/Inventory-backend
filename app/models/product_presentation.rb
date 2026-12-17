class ProductPresentation < ApplicationRecord
  belongs_to :product

  validates :name, presence: true
  validates :quantity_in_base_units, numericality: { greater_than: 0 }
  validates :price, numericality: { greater_than_or_equal_to: 0 }
  validates :cost, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validate :unique_barcode_globally

  private

  def unique_barcode_globally
    return if barcode.blank?
    clean_code = barcode.to_s.strip.downcase

    # 1. Verificar otras presentaciones
    scope = ProductPresentation.where("LOWER(barcode) = ?", clean_code)
    scope = scope.where.not(id: id) if id.present?
    existing_pres = scope.includes(:product).first
    if existing_pres
      prod_name = existing_pres.product&.name || "otro producto"
      errors.add(:barcode, "ya está asociado a la presentación '#{existing_pres.name}' del producto #{prod_name}")
      return
    end

    # 2. Verificar códigos de productos
    existing_pb = ProductBarcode.includes(:product).where("LOWER(barcode) = ?", clean_code).first
    if existing_pb
      prod_name = existing_pb.product&.name || "otro producto"
      errors.add(:barcode, "ya está registrado como código de barras en el producto #{prod_name}")
    end
  end
end
