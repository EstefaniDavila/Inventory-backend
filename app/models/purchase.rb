class Purchase < ApplicationRecord
  DOCUMENT_TYPES = %w[factura boleta ticket otro].freeze
  STATUSES = %w[draft confirmed cancelled].freeze

  belongs_to :company
  belongs_to :user
  has_many :purchase_items, dependent: :destroy

  accepts_nested_attributes_for :purchase_items, allow_destroy: true

  validates :purchase_date, presence: true
  validates :document_type, presence: true, inclusion: { in: DOCUMENT_TYPES }
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :subtotal, numericality: { greater_than_or_equal_to: 0 }
  validates :discount, numericality: { greater_than_or_equal_to: 0 }
  validates :total, numericality: { greater_than_or_equal_to: 0 }

  scope :by_status, ->(st) { where(status: st) if st.present? }
  scope :search_query, ->(q) {
    if q.present?
      pattern = "%#{q.to_s.strip}%"
      joins(:company).where(
        "purchases.series ILIKE :p OR purchases.number ILIKE :p OR companies.business_name ILIKE :p OR companies.ruc ILIKE :p",
        p: pattern
      )
    end
  }

  def calculate_totals!
    self.subtotal = purchase_items.reject(&:marked_for_destruction?).sum { |item| (item.quantity.to_d * item.unit_cost.to_d).round(2) }
    self.total = [subtotal - (discount || 0).to_d, 0].max.round(2)
  end

  def confirm!(acting_user)
    raise StandardError, "Solo se pueden confirmar compras en estado borrador (draft)." unless status == "draft"
    raise StandardError, "La compra debe tener al menos un producto." if purchase_items.empty?

    Purchase.transaction do
      purchase_items.each do |item|
        unless item.product&.active? && item.product_presentation&.active?
          raise StandardError, "El producto o su presentación están inactivos para el ítem #{item.product&.name}."
        end

        if item.product.tracks_expiration?
          if item.batch_number.blank? || item.expiration_date.blank?
            raise StandardError, "El lote y fecha de vencimiento son obligatorios para #{item.product.name}."
          end
        end

        batch = nil
        if item.batch_number.present?
          batch = ProductBatch.find_or_initialize_by(product_id: item.product_id, batch_number: item.batch_number)
          batch.expiration_date = item.expiration_date if item.expiration_date.present?
          batch.cost_per_base_unit = item.cost_per_base_unit if item.cost_per_base_unit.to_d > 0
          batch.quantity = (batch.quantity || 0) + item.base_quantity
          batch.active = true
          batch.save!
        end

        InventoryMovement.create!(
          product_id: item.product_id,
          product_batch_id: batch&.id,
          movement_type: "purchase_entry",
          quantity: item.base_quantity,
          unit_cost: item.cost_per_base_unit,
          reference_type: "Purchase",
          reference_id: id,
          notes: "Entrada por Compra #{series}-#{number} / Proveedor: #{company.business_name}",
          user_id: acting_user.id
        )
      end

      calculate_totals!
      update!(status: "confirmed")
    end
  end

  def cancel!(acting_user, reason = nil)
    raise StandardError, "Solo se pueden cancelar compras confirmadas." unless status == "confirmed"

    Purchase.transaction do
      # 1. Check all items for potential negative stock
      purchase_items.each do |item|
        current_prod_stock = item.product.current_stock
        if current_prod_stock < item.base_quantity
          raise StandardError, "No se puede cancelar la compra porque causaría stock negativo en el producto #{item.product.name} (Stock actual: #{current_prod_stock}, Requerido: #{item.base_quantity})."
        end

        if item.batch_number.present?
          batch = ProductBatch.find_by(product_id: item.product_id, batch_number: item.batch_number)
          if batch && batch.quantity < item.base_quantity
            raise StandardError, "No se puede cancelar la compra porque causaría stock negativo en el lote #{batch.batch_number} (Stock del lote: #{batch.quantity}, Requerido: #{item.base_quantity})."
          end
        end
      end

      # 2. Apply reverse movements & reduce batch quantities
      purchase_items.each do |item|
        batch = ProductBatch.find_by(product_id: item.product_id, batch_number: item.batch_number) if item.batch_number.present?
        if batch
          batch.update!(quantity: batch.quantity - item.base_quantity)
        end

        InventoryMovement.create!(
          product_id: item.product_id,
          product_batch_id: batch&.id,
          movement_type: "purchase_cancellation",
          quantity: item.base_quantity,
          unit_cost: item.cost_per_base_unit,
          reference_type: "Purchase",
          reference_id: id,
          notes: "Cancelación de Compra #{series}-#{number}. Motivo: #{reason.presence || 'Sin motivo'}",
          user_id: acting_user.id
        )
      end

      cancel_note = "Cancelada por #{acting_user.name} el #{Time.current.strftime('%Y-%m-%d %H:%M')}. Motivo: #{reason.presence || 'Sin motivo especificado'}"
      new_notes = [notes, cancel_note].reject(&:blank?).join("\n")
      update!(status: "cancelled", notes: new_notes)
    end
  end
end
