module Api
  module V1
    class ProductsController < ApplicationController
      include Paginatable
      before_action :set_product, only: [:show, :update, :destroy]

      ALLOWED_SORTS = {
        "name" => :name,
        "public_price" => :public_price,
        "cost" => :cost,
        "created_at" => :created_at,
        "internal_code" => :internal_code
      }.freeze

      def index
        scope = Product.all
        scope = scope.search_query(params[:search]) if params[:search].present?
        scope = scope.by_category(params[:category_id]) if params[:category_id].present?
        scope = scope.by_brand(params[:brand_id]) if params[:brand_id].present?
        if params[:active].present?
          scope = scope.where(active: ActiveModel::Type::Boolean.new.cast(params[:active]))
        end

        sort_field = ALLOWED_SORTS[params[:sort_by].to_s] || :name
        sort_dir = params[:sort_dir].to_s.downcase == "desc" ? :desc : :asc

        ordered = Product.where(id: scope.select(:id))
                         .includes(:category, :brand, :product_barcodes, :product_presentations)
                         .with_attached_image
                         .order(sort_field => sort_dir, id: :asc)

        paged_products, meta = paginate_relation(ordered, default_per_page: 10)
        stock_map = Product.stock_map_for(paged_products.map(&:id))

        render json: {
          products: paged_products.map { |p| format_product(p, stock_override: stock_map[p.id] || 0.0) },
          pagination: meta
        }, status: :ok
      end

      def show
        render json: { product: format_product(@product) }, status: :ok
      end

      def create
        raw_image = params[:image] || params.dig(:product, :image)
        clean_params = product_params
        clean_params = clean_params.except(:image) if raw_image.is_a?(String)

        initial_stock = (params[:initial_stock].presence || params.dig(:product, :initial_stock).presence).to_d
        batch_number = params[:batch_number].presence || params.dig(:product, :batch_number).presence
        expiration_date = params[:expiration_date].presence || params.dig(:product, :expiration_date).presence

        if initial_stock < 0
          return render json: { errors: [ "El stock inicial no puede ser negativo" ] }, status: :unprocessable_entity
        end

        product = Product.new(clean_params)
        product.tracks_expiration = true if expiration_date.present?
        attach_custom_image(product, raw_image) if raw_image.is_a?(String)

        ActiveRecord::Base.transaction do
          unless product.save
            return render json: { errors: product.errors.full_messages }, status: :unprocessable_entity
          end

          if initial_stock > 0 || batch_number.present? || expiration_date.present?
            batch = ProductBatch.apply_entry!(
              product: product,
              quantity: initial_stock > 0 ? initial_stock : 0,
              unit_cost: product.cost,
              batch_number: batch_number,
              expiration_date: expiration_date,
              default_prefix: "INI-#{product.internal_code}"
            )

            if initial_stock > 0
              InventoryMovement.create!(
                product_id: product.id,
                product_batch_id: batch&.id,
                movement_type: "adjustment_in",
                quantity: initial_stock,
                unit_cost: product.cost || 0,
                reference_type: "InitialStock",
                notes: "Stock inicial al registrar producto",
                user_id: current_user.id
              )
            end
          end
        end

        render json: { product: format_product(product), message: "Producto registrado exitosamente" }, status: :created
      rescue StandardError => e
        render json: { errors: [ e.message ] }, status: :unprocessable_entity
      end

      def update
        if params[:remove_image].to_s == "true" || params.dig(:product, :remove_image).to_s == "true"
          @product.image.purge if @product.image.attached?
        end

        raw_image = params[:image] || params.dig(:product, :image)
        clean_params = product_params
        clean_params = clean_params.except(:image) if raw_image.is_a?(String)
        convert_mult = (params[:convert_stock_multiplier].presence || params.dig(:product, :convert_stock_multiplier).presence).to_d
        add_stock = (params[:add_stock].presence || params.dig(:product, :add_stock).presence).to_d
        raw_set_stock = params[:set_stock].presence || params.dig(:product, :set_stock).presence
        set_stock = raw_set_stock.present? ? raw_set_stock.to_d : nil
        batch_number = params[:batch_number].presence || params.dig(:product, :batch_number).presence
        expiration_date = params[:expiration_date].presence || params.dig(:product, :expiration_date).presence

        if add_stock < 0 || (set_stock && set_stock < 0)
          return render json: { errors: [ "El stock no puede ser negativo" ] }, status: :unprocessable_entity
        end

        attach_custom_image(@product, raw_image) if raw_image.is_a?(String)

        ActiveRecord::Base.transaction do
          old_unit = @product.base_unit
          @product.assign_attributes(clean_params)
          @product.tracks_expiration = true if expiration_date.present?
          unless @product.save
            return render json: { errors: @product.errors.full_messages }, status: :unprocessable_entity
          end

          if set_stock.present?
            current = @product.current_stock.to_d
            diff = (set_stock - current).round(2)

            if diff > 0
              batch = ProductBatch.apply_entry!(
                product: @product,
                quantity: diff,
                unit_cost: @product.cost,
                batch_number: batch_number,
                expiration_date: expiration_date,
                default_prefix: "LOT-#{@product.internal_code}"
              )

              InventoryMovement.create!(
                product_id: @product.id,
                product_batch_id: batch&.id,
                movement_type: "adjustment_in",
                quantity: diff,
                unit_cost: @product.cost || 0,
                reference_type: "ManualAdjustment",
                notes: "Corrección de stock real al editar producto",
                user_id: current_user.id
              )
            elsif diff < 0
              to_deduct = diff.abs
              @product.product_batches.with_stock.order(expiration_date: :asc, created_at: :asc).each do |batch|
                break if to_deduct <= 0
                take = [ batch.quantity, to_deduct ].min
                batch.update!(quantity: (batch.quantity - take).round(2))
                to_deduct -= take
              end

              InventoryMovement.create!(
                product_id: @product.id,
                movement_type: "adjustment_out",
                quantity: diff.abs,
                unit_cost: @product.cost || 0,
                reference_type: "ManualAdjustment",
                notes: "Corrección de stock real al editar producto",
                user_id: current_user.id
              )
            elsif expiration_date.present? || batch_number.present?
              update_or_create_product_batch!(@product, batch_number, expiration_date)
            end
          else
            if convert_mult > 1
              current = @product.current_stock.to_d
              if current > 0
                added_qty = (current * (convert_mult - 1)).round(2)
                if added_qty > 0
                  @product.product_batches.with_stock.each do |batch|
                    batch.update!(
                      quantity: (batch.quantity * convert_mult).round(2),
                      cost_per_base_unit: (batch.cost_per_base_unit / convert_mult).round(4)
                    )
                  end

                  InventoryMovement.create!(
                    product_id: @product.id,
                    movement_type: "adjustment_in",
                    quantity: added_qty,
                    unit_cost: @product.cost || 0,
                    reference_type: "UnitConversion",
                    notes: "Conversión de unidades: #{current.to_f} #{old_unit} x#{convert_mult.to_f} = #{(current * convert_mult).to_f} #{@product.base_unit}",
                    user_id: current_user.id
                  )
                end
              end
            end

            if add_stock > 0
              batch = ProductBatch.apply_entry!(
                product: @product,
                quantity: add_stock,
                unit_cost: @product.cost,
                batch_number: batch_number,
                expiration_date: expiration_date,
                default_prefix: "LOT-#{@product.internal_code}"
              )

              InventoryMovement.create!(
                product_id: @product.id,
                product_batch_id: batch&.id,
                movement_type: "adjustment_in",
                quantity: add_stock,
                unit_cost: @product.cost || 0,
                reference_type: "ManualAdjustment",
                notes: "Ingreso desde edición de producto",
                user_id: current_user.id
              )
            elsif expiration_date.present? || batch_number.present?
              update_or_create_product_batch!(@product, batch_number, expiration_date)
            end
          end
        end

        render json: { product: format_product(@product.reload), message: "Producto actualizado exitosamente" }, status: :ok
      rescue StandardError => e
        render json: { errors: [ e.message ] }, status: :unprocessable_entity
      end

      def destroy
        @product.soft_delete
        render json: { message: "Producto desactivado exitosamente", product: format_product(@product) }, status: :ok
      end

      # GET /api/v1/products/barcode/:barcode
      def barcode
        code = params[:barcode].to_s.strip

        # 1. Buscar en códigos de barras del producto
        product_barcode = ProductBarcode.includes(product: [:category, :brand, :product_barcodes, :product_presentations, image_attachment: :blob])
                                        .find_by(barcode: code)

        if product_barcode
          render json: {
            product: format_product(product_barcode.product),
            matched_barcode: product_barcode.barcode,
            matched_presentation: nil,
            barcode_source: "product"
          }, status: :ok
          return
        end

        # 2. Buscar en códigos de barras de presentaciones
        presentation = ProductPresentation.includes(product: [:category, :brand, :product_barcodes, :product_presentations, image_attachment: :blob])
                                          .find_by(barcode: code)

        if presentation
          render json: {
            product: format_product(presentation.product),
            matched_barcode: presentation.barcode,
            matched_presentation: {
              id: presentation.id,
              name: presentation.name,
              quantity_in_base_units: presentation.quantity_in_base_units.to_f,
              price: presentation.price.to_f,
              cost: presentation.cost.to_f,
              barcode: presentation.barcode,
              can_be_sold: presentation.can_be_sold,
              active: presentation.active
            },
            barcode_source: "presentation"
          }, status: :ok
          return
        end

        # 3. Buscar por código interno del producto (ej: PRD-000001)
        product_by_internal = Product.includes(:category, :brand, :product_barcodes, :product_presentations)
                                     .with_attached_image
                                     .find_by("LOWER(internal_code) = ?", code.downcase)

        if product_by_internal
          render json: {
            product: format_product(product_by_internal),
            matched_barcode: product_by_internal.internal_code,
            matched_presentation: nil,
            barcode_source: "internal_code"
          }, status: :ok
          return
        end

        render json: { error: "No se encontró ningún producto o presentación con el código de barras: #{code}" }, status: :not_found
      end

      private

      def set_product
        @product = Product.includes(:category, :brand, :product_barcodes, :product_presentations).with_attached_image.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Producto no encontrado" }, status: :not_found
      end

      def update_or_create_product_batch!(product, batch_number, expiration_date)
        existing_batch = product.product_batches.with_stock.order(created_at: :desc).first
        if existing_batch
          existing_batch.update!(
            expiration_date: expiration_date.presence || existing_batch.expiration_date,
            batch_number: batch_number.presence || existing_batch.batch_number
          )
        else
          ProductBatch.apply_entry!(
            product: product,
            quantity: [ product.current_stock.to_d, 0 ].max,
            unit_cost: product.cost,
            batch_number: batch_number,
            expiration_date: expiration_date,
            default_prefix: "INI-#{product.internal_code}"
          )
        end
      end

      def image_url_for(product)
        return nil unless product.image.attached?

        if respond_to?(:request) && request.present?
          Rails.application.routes.url_helpers.rails_blob_url(product.image, host: request.base_url)
        else
          Rails.application.routes.url_helpers.rails_blob_path(product.image, only_path: true)
        end
      rescue StandardError
        nil
      end

      def attach_custom_image(product, raw_image)
        return if raw_image.blank?

        if raw_image.start_with?("data:image/")
          match = raw_image.match(/\Adata:(image\/[a-zA-Z0-9+.-]+);base64,(.+)\z/m)
          return unless match

          content_type = match[1]
          decoded_data = Base64.decode64(match[2])
          ext = content_type.split("/").last.sub("jpeg", "jpg")
          filename = "product_#{product.id || 'new'}_#{Time.current.to_i}.#{ext}"

          product.image.attach(
            io: StringIO.new(decoded_data),
            filename: filename,
            content_type: content_type
          )
        end
      end

      def format_product(p, stock_override: nil)
        {
          id: p.id,
          internal_code: p.internal_code,
          name: p.name,
          description: p.description,
          base_unit: p.base_unit,
          public_price: p.public_price.to_f,
          cost: p.cost.to_f,
          minimum_stock: p.minimum_stock,
          tracks_expiration: p.tracks_expiration,
          allows_fractional_sale: p.allows_fractional_sale,
          active: p.active,
          current_stock: stock_override.nil? ? p.current_stock : stock_override.to_f,
          image_url: image_url_for(p),
          created_at: p.created_at,
          updated_at: p.updated_at,
          category: p.category ? { id: p.category.id, name: p.category.name } : nil,
          brand: p.brand ? { id: p.brand.id, name: p.brand.name } : nil,
          barcodes: p.product_barcodes.map do |b|
            {
              id: b.id,
              barcode: b.barcode,
              barcode_type: b.barcode_type,
              is_primary: b.is_primary,
              active: b.active
            }
          end,
          presentations: p.product_presentations.map do |pr|
            {
              id: pr.id,
              name: pr.name,
              quantity_in_base_units: pr.quantity_in_base_units.to_f,
              price: pr.price.to_f,
              cost: pr.cost.to_f,
              barcode: pr.barcode,
              can_be_sold: pr.can_be_sold,
              active: pr.active
            }
          end
        }
      end

      def product_params
        params.require(:product).permit(
          :category_id,
          :brand_id,
          :internal_code,
          :name,
          :description,
          :base_unit,
          :public_price,
          :cost,
          :minimum_stock,
          :tracks_expiration,
          :allows_fractional_sale,
          :active,
          :image,
          product_barcodes_attributes: [:id, :barcode, :barcode_type, :is_primary, :active, :_destroy],
          product_presentations_attributes: [:id, :name, :quantity_in_base_units, :price, :cost, :barcode, :can_be_sold, :active, :_destroy]
        )
      end
    end
  end
end
