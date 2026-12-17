class Sale < ApplicationRecord
  DOCUMENT_TYPES = %w[boleta factura ticket nota_venta].freeze
  STATUSES = %w[completed cancelled].freeze

  belongs_to :user
  belongs_to :cash_shift, optional: true
  has_many :sale_items, dependent: :destroy
  has_many :sale_payments, dependent: :destroy

  accepts_nested_attributes_for :sale_items, allow_destroy: true
  accepts_nested_attributes_for :sale_payments, allow_destroy: true

  validates :customer_name, presence: true
  validates :document_type, inclusion: { in: DOCUMENT_TYPES }
  validates :status, inclusion: { in: STATUSES }
  validates :sale_number, presence: true, uniqueness: true
  validates :subtotal, numericality: { greater_than_or_equal_to: 0 }
  validates :discount, numericality: { greater_than_or_equal_to: 0 }
  validates :total, numericality: { greater_than_or_equal_to: 0 }

  before_validation :generate_sale_number, on: :create

  scope :by_status, ->(st) { where(status: st) if st.present? }
  scope :date_range, ->(from, to) {
    rel = all
    rel = rel.where("created_at >= ?", from.to_date.beginning_of_day) if from.present?
    rel = rel.where("created_at <= ?", to.to_date.end_of_day) if to.present?
    rel
  }
  scope :search_query, ->(q) {
    if q.present?
      pattern = "%#{q.to_s.strip}%"
      where("sale_number ILIKE :p OR customer_name ILIKE :p OR customer_document ILIKE :p", p: pattern)
    end
  }

  def self.create_and_process!(attributes, user:, cash_shift: nil)
    transaction do
      sale = new(attributes.except(:items, :payments))
      sale.user = user
      sale.cash_shift = cash_shift || CashShift.current_for(user)

      raw_items = attributes[:items] || []
      raise StandardError, "La venta debe tener al menos un producto." if raw_items.empty?

      raw_payments = attributes[:payments] || []
      raise StandardError, "Debe registrar al menos un método de pago." if raw_payments.empty?

      # 1. First Pass: Validate stock availability for all products
      needed_stock_by_product = Hash.new(0.0)
      raw_items.each do |item_data|
        prod = Product.find(item_data[:product_id])
        raise StandardError, "El producto '#{prod.name}' no está activo." unless prod.active?

        pres = if item_data[:product_presentation_id].present?
                 prod.product_presentations.find(item_data[:product_presentation_id])
               else
                 prod.product_presentations.find_by(name: "Unidad")
               end

        qty = item_data[:quantity].to_d
        raise StandardError, "La cantidad debe ser mayor a 0." if qty <= 0

        multiplier = pres ? pres.quantity_in_base_units.to_d : 1.0.to_d
        base_qty = qty * multiplier
        needed_stock_by_product[prod.id] += base_qty
      end

      # Verify total stock per product (prevent negative stock)
      needed_stock_by_product.each do |prod_id, needed_base|
        prod = Product.find(prod_id)
        available = prod.current_stock
        if available < needed_base
          raise StandardError, "Stock insuficiente para '#{prod.name}'. Disponible: #{available} unidades, Solicitado: #{needed_base} unidades."
        end
      end

      # 2. Build items and allocate batches (FEFO: expiring first)
      total_subtotal = 0.0.to_d
      created_movements = []

      raw_items.each do |item_data|
        prod = Product.find(item_data[:product_id])
        pres = if item_data[:product_presentation_id].present?
                 prod.product_presentations.find(item_data[:product_presentation_id])
               else
                 prod.product_presentations.find_by(name: "Unidad")
               end

        qty = item_data[:quantity].to_d
        multiplier = pres ? pres.quantity_in_base_units.to_d : 1.0.to_d
        base_qty = qty * multiplier
        unit_price = item_data[:unit_price].present? ? item_data[:unit_price].to_d : (pres&.price || prod.public_price).to_d
        line_subtotal = (qty * unit_price).round(2)
        line_discount = (item_data[:discount] || 0).to_d
        line_total = [line_subtotal - line_discount, 0].max.round(2)
        total_subtotal += line_subtotal

        # Batch allocation (FEFO)
        remaining_to_allocate = base_qty
        batches = prod.product_batches.with_stock.order(Arel.sql("expiration_date ASC NULLS LAST, created_at ASC"))

        if batches.any?
          batches.each do |batch|
            break if remaining_to_allocate <= 0

            alloc_qty = [batch.quantity, remaining_to_allocate].min
            batch.update!(quantity: batch.quantity - alloc_qty)
            remaining_to_allocate -= alloc_qty

            mov = InventoryMovement.create!(
              product_id: prod.id,
              product_batch_id: batch.id,
              movement_type: "sale",
              quantity: alloc_qty,
              unit_cost: batch.cost_per_base_unit,
              reference_type: "Sale",
              reference_id: nil,
              notes: "Salida por Venta / Cliente: #{sale.customer_name}",
              user_id: user.id
            )
            created_movements << mov
          end

          if remaining_to_allocate > 0
            mov = InventoryMovement.create!(
              product_id: prod.id,
              product_batch_id: nil,
              movement_type: "sale",
              quantity: remaining_to_allocate,
              unit_cost: prod.cost,
              reference_type: "Sale",
              reference_id: nil,
              notes: "Salida por Venta (sin lote) / Cliente: #{sale.customer_name}",
              user_id: user.id
            )
            created_movements << mov
          end
        else
          mov = InventoryMovement.create!(
            product_id: prod.id,
            product_batch_id: nil,
            movement_type: "sale",
            quantity: base_qty,
            unit_cost: prod.cost,
            reference_type: "Sale",
            reference_id: nil,
            notes: "Salida por Venta / Cliente: #{sale.customer_name}",
            user_id: user.id
          )
          created_movements << mov
        end

        primary_batch = batches.first

        sale.sale_items.build(
          product: prod,
          product_presentation: pres,
          product_batch: primary_batch,
          quantity: qty,
          base_quantity: base_qty,
          unit_price: unit_price,
          subtotal: line_subtotal,
          discount: line_discount,
          total: line_total
        )
      end

      sale.subtotal = total_subtotal
      sale.discount = (attributes[:discount] || 0).to_d
      sale.total = [sale.subtotal - sale.discount, 0].max.round(2)

      # 3. Build Payments & Verify sum
      total_paid = 0.0.to_d
      raw_payments.each do |pm|
        pay_amount = pm[:amount].to_d
        total_paid += pay_amount
        sale.sale_payments.build(
          payment_method: pm[:payment_method],
          amount: pay_amount,
          amount_tendered: pm[:amount_tendered],
          change_amount: pm[:change_amount],
          reference: pm[:reference]
        )
      end

      if total_paid < sale.total
        raise StandardError, "El total pagado (S/ #{total_paid}) es menor al total de la venta (S/ #{sale.total})."
      end

      sale.save!

      # Update reference_id on created inventory movements
      created_movements.each do |mov|
        mov.update_columns(reference_id: sale.id)
      end

      sale
    end
  end

  def cancel!(acting_user, reason = nil)
    raise StandardError, "Solo se pueden anular ventas completadas." unless status == "completed"

    Sale.transaction do
      movements = InventoryMovement.where(reference_type: "Sale", reference_id: id, movement_type: "sale")
      movements.each do |mov|
        if mov.product_batch_id.present?
          batch = ProductBatch.find_by(id: mov.product_batch_id)
          batch.update!(quantity: batch.quantity + mov.quantity) if batch
        end

        InventoryMovement.create!(
          product_id: mov.product_id,
          product_batch_id: mov.product_batch_id,
          movement_type: "sale_cancellation",
          quantity: mov.quantity,
          unit_cost: mov.unit_cost,
          reference_type: "Sale",
          reference_id: id,
          notes: "Reversión por Anulación de Venta #{sale_number} - Razón: #{reason || 'No especificada'}",
          user_id: acting_user.id
        )
      end

      update!(
        status: "cancelled",
        notes: [notes, "ANULADA el #{Time.current.strftime('%d/%m/%Y %H:%M')} por #{acting_user.name}. Motivo: #{reason}"].compact.join("\n")
      )
    end
  end

  private

  def generate_sale_number
    return if sale_number.present?

    prefix = case document_type
             when "factura" then "F001"
             when "ticket"  then "T001"
             else "B001"
             end
    self.series = prefix

    last_sale = Sale.where(series: series).order(id: :desc).first
    next_num = if last_sale && last_sale.number.present?
                 last_sale.number.to_i + 1
               else
                 1
               end

    self.number = next_num.to_s.rjust(6, "0")
    self.sale_number = "#{series}-#{number}"
  end
end
