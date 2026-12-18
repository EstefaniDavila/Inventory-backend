module Api
  module V1
    class InventoryController < ApplicationController
      # GET /api/v1/inventory
      def index
        products = Product.includes(:category, :brand, :inventory_movements, :product_presentations).active
        products = products.search_query(params[:search]) if params[:search].present?
        products = products.by_category(params[:category_id]) if params[:category_id].present?
        products = products.by_brand(params[:brand_id]) if params[:brand_id].present?
        products = products.order(:name)

        items = products.map do |p|
          stock = p.current_stock
          status = p.stock_status
          {
            id: p.id,
            internal_code: p.internal_code,
            name: p.name,
            category_name: p.category&.name,
            brand_name: p.brand&.name,
            base_unit: p.base_unit,
            current_stock: stock,
            minimum_stock: p.minimum_stock.to_f,
            stock_status: status,
            tracks_expiration: p.tracks_expiration,
            presentations: p.product_presentations.select(&:active).map do |pr|
              {
                id: pr.id,
                name: pr.name,
                quantity_in_base_units: pr.quantity_in_base_units.to_f,
                can_be_sold: pr.can_be_sold,
                active: pr.active
              }
            end
          }
        end

        if params[:stock_status].present?
          items = items.select { |item| item[:stock_status] == params[:stock_status] }
        end

        render json: { inventory: items }, status: :ok
      end

      # GET /api/v1/inventory/low_stock
      def low_stock
        products = Product.includes(:category, :brand, :inventory_movements).active.order(:name)
        low_items = products.map do |p|
          stock = p.current_stock
          min = p.minimum_stock.to_f
          next unless stock <= min

          {
            id: p.id,
            internal_code: p.internal_code,
            name: p.name,
            category_name: p.category&.name,
            brand_name: p.brand&.name,
            base_unit: p.base_unit,
            current_stock: stock,
            minimum_stock: min,
            stock_status: p.stock_status
          }
        end.compact

        render json: { low_stock: low_items }, status: :ok
      end

      # GET /api/v1/inventory/expired
      def expired
        batches = ProductBatch.includes(:product).with_stock.expired.order(:expiration_date)

        items = batches.map do |b|
          {
            id: b.id,
            product_id: b.product_id,
            product_name: b.product&.name,
            product_code: b.product&.internal_code,
            base_unit: b.product&.base_unit,
            batch_number: b.batch_number,
            expiration_date: b.expiration_date,
            quantity: b.quantity.to_f,
            cost_per_base_unit: b.cost_per_base_unit.to_f,
            days_expired: (Date.current - b.expiration_date).to_i,
            status: "Vencido"
          }
        end

        render json: { expired_batches: items }, status: :ok
      end

      # GET /api/v1/inventory/expiring
      def expiring
        days = params[:days].presence ? params[:days].to_i : 30
        batches = ProductBatch.includes(:product).with_stock.expiring_in(days).order(:expiration_date)

        items = batches.map do |b|
          days_rem = (b.expiration_date - Date.current).to_i
          {
            id: b.id,
            product_id: b.product_id,
            product_name: b.product&.name,
            product_code: b.product&.internal_code,
            base_unit: b.product&.base_unit,
            batch_number: b.batch_number,
            expiration_date: b.expiration_date,
            quantity: b.quantity.to_f,
            cost_per_base_unit: b.cost_per_base_unit.to_f,
            days_remaining: days_rem,
            status: days_rem < 0 ? "Vencido" : "Próximo a vencer"
          }
        end

        render json: { expiring_batches: items, days: days }, status: :ok
      end

      # GET /api/v1/inventory/batches
      def batches
        batches_rel = ProductBatch.includes(:product).all
        batches_rel = batches_rel.where(product_id: params[:product_id]) if params[:product_id].present?
        batches_rel = batches_rel.with_stock if params[:with_stock] == "true"
        batches_rel = batches_rel.order(created_at: :desc)

        items = batches_rel.map do |b|
          {
            id: b.id,
            product_id: b.product_id,
            product_name: b.product&.name,
            product_code: b.product&.internal_code,
            base_unit: b.product&.base_unit,
            batch_number: b.batch_number,
            expiration_date: b.expiration_date,
            quantity: b.quantity.to_f,
            cost_per_base_unit: b.cost_per_base_unit.to_f,
            days_until_expiration: b.days_until_expiration,
            status: b.status,
            active: b.active
          }
        end

        render json: { batches: items }, status: :ok
      end

      # GET /api/v1/inventory/movements (Kardex)
      def movements
        movements_rel = InventoryMovement.includes(:product, :product_batch, :user).all
        movements_rel = movements_rel.by_product(params[:product_id]) if params[:product_id].present?
        movements_rel = movements_rel.by_batch(params[:product_batch_id]) if params[:product_batch_id].present?
        movements_rel = movements_rel.by_movement_type(params[:movement_type]) if params[:movement_type].present?
        movements_rel = movements_rel.date_range(params[:date_from], params[:date_to])

        # To calculate accurate running balance, process in chronological order
        chronological = movements_rel.order(created_at: :asc, id: :asc)

        # Track balances per product
        running_balances = Hash.new(0.0)

        all_movements = chronological.map do |m|
          qty = m.quantity.to_f
          if m.entry?
            running_balances[m.product_id] += qty
          else
            running_balances[m.product_id] -= qty
          end

          {
            id: m.id,
            created_at: m.created_at,
            product_id: m.product_id,
            product_name: m.product&.name,
            product_code: m.product&.internal_code,
            base_unit: m.product&.base_unit,
            product_batch_id: m.product_batch_id,
            batch_number: m.product_batch&.batch_number,
            movement_type: m.movement_type,
            quantity: qty,
            entry_quantity: m.entry? ? qty : nil,
            exit_quantity: m.exit? ? qty : nil,
            balance: running_balances[m.product_id].round(2),
            unit_cost: m.unit_cost.to_f,
            reference_type: m.reference_type,
            reference_id: m.reference_id,
            notes: m.notes,
            user_id: m.user_id,
            user_name: m.user&.name
          }
        end

        # Return latest movements first
        render json: { movements: all_movements.reverse }, status: :ok
      end

      # POST /api/v1/inventory/adjustments
      def adjustments
        product = Product.active.find_by(id: params[:product_id])
        return render json: { error: "Producto no encontrado o inactivo" }, status: :not_found unless product

        movement_type = params[:movement_type]
        unless %w[adjustment_in adjustment_out].include?(movement_type)
          return render json: { error: "Tipo de movimiento inválido. Debe ser adjustment_in o adjustment_out." }, status: :unprocessable_entity
        end

        quantity = params[:quantity].to_d
        if quantity <= 0
          return render json: { error: "La cantidad debe ser mayor a 0." }, status: :unprocessable_entity
        end

        notes = params[:notes].to_s.strip
        if notes.blank?
          return render json: { error: "El motivo del ajuste es obligatorio." }, status: :unprocessable_entity
        end

        batch = nil
        if params[:product_batch_id].present?
          batch = ProductBatch.find_by(id: params[:product_batch_id], product_id: product.id)
          return render json: { error: "Lote no encontrado para este producto" }, status: :not_found unless batch
        end

        unit_cost = params[:unit_cost].present? ? params[:unit_cost].to_d : (batch&.cost_per_base_unit || product.cost || 0.0)

        # Validation for exit: do not allow negative stock
        if movement_type == "adjustment_out"
          current_stock = product.current_stock
          if current_stock < quantity
            return render json: { error: "Stock insuficiente para realizar el ajuste de salida. Stock actual: #{current_stock} #{product.base_unit}." }, status: :unprocessable_entity
          end

          if batch && batch.quantity < quantity
            return render json: { error: "Stock de lote insuficiente para realizar el ajuste de salida. Stock del lote: #{batch.quantity} #{product.base_unit}." }, status: :unprocessable_entity
          end
        end

        InventoryMovement.transaction do
          if batch
            new_batch_qty = movement_type == "adjustment_in" ? (batch.quantity + quantity) : (batch.quantity - quantity)
            batch.update!(quantity: new_batch_qty)
          elsif movement_type == "adjustment_in" && (params[:batch_number].present? || params[:expiration_date].present?)
            batch = ProductBatch.apply_entry!(
              product: product,
              quantity: quantity,
              unit_cost: unit_cost,
              batch_number: params[:batch_number],
              expiration_date: params[:expiration_date],
              default_prefix: "LOT"
            )
            product.update!(tracks_expiration: true) if params[:expiration_date].present? && !product.tracks_expiration?
          end

          movement = InventoryMovement.create!(
            product_id: product.id,
            product_batch_id: batch&.id,
            movement_type: movement_type,
            quantity: quantity,
            unit_cost: unit_cost,
            reference_type: "ManualAdjustment",
            notes: notes,
            user_id: current_user.id
          )

          render json: {
            message: "Ajuste de inventario registrado exitosamente",
            movement: {
              id: movement.id,
              product_id: movement.product_id,
              movement_type: movement.movement_type,
              quantity: movement.quantity.to_f,
              current_product_stock: product.current_stock
            }
          }, status: :created
        end
      rescue StandardError => e
        render json: { error: e.message }, status: :unprocessable_entity
      end
    end
  end
end
