module Api
  module V1
    class ProductsController < ApplicationController
      before_action :set_product, only: [:show, :update, :destroy]

      def index
        products = Product.includes(:category, :brand, :product_barcodes, :product_presentations).with_attached_image.all
        products = products.search_query(params[:search]) if params[:search].present?
        products = products.by_category(params[:category_id]) if params[:category_id].present?
        products = products.by_brand(params[:brand_id]) if params[:brand_id].present?
        if params[:active].present?
          products = products.where(active: ActiveModel::Type::Boolean.new.cast(params[:active]))
        end
        products = products.order(:name)

        render json: {
          products: products.map { |p| format_product(p) }
        }, status: :ok
      end

      def show
        render json: { product: format_product(@product) }, status: :ok
      end

      def create
        raw_image = params[:image] || params.dig(:product, :image)
        clean_params = product_params
        clean_params = clean_params.except(:image) if raw_image.is_a?(String)

        product = Product.new(clean_params)
        attach_custom_image(product, raw_image) if raw_image.is_a?(String)

        if product.save
          render json: { product: format_product(product), message: "Producto registrado exitosamente" }, status: :created
        else
          render json: { errors: product.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def update
        if params[:remove_image].to_s == "true" || params.dig(:product, :remove_image).to_s == "true"
          @product.image.purge if @product.image.attached?
        end

        raw_image = params[:image] || params.dig(:product, :image)
        clean_params = product_params
        clean_params = clean_params.except(:image) if raw_image.is_a?(String)

        attach_custom_image(@product, raw_image) if raw_image.is_a?(String)

        if @product.update(clean_params)
          render json: { product: format_product(@product), message: "Producto actualizado exitosamente" }, status: :ok
        else
          render json: { errors: @product.errors.full_messages }, status: :unprocessable_entity
        end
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

        render json: { error: "No se encontró ningún producto o presentación con el código de barras: #{code}" }, status: :not_found
      end

      private

      def set_product
        @product = Product.includes(:category, :brand, :product_barcodes, :product_presentations).with_attached_image.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Producto no encontrado" }, status: :not_found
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

      def format_product(p)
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
          current_stock: p.current_stock,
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
