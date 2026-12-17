module Api
  module V1
    class SalesController < ApplicationController
      before_action :set_sale, only: [:show, :cancel]

      def index
        sales = Sale.includes(:user, :sale_payments, sale_items: [:product, :product_presentation])
                    .order(created_at: :desc)

        sales = sales.by_status(params[:status]) if params[:status].present?
        sales = sales.date_range(params[:from], params[:to]) if params[:from].present? || params[:to].present?
        sales = sales.search_query(params[:q]) if params[:q].present?

        page = [params[:page].to_i, 1].max
        per_page = [params[:per_page].to_i, 20].max
        total_count = sales.count
        sales = sales.offset((page - 1) * per_page).limit(per_page)

        render json: {
          sales: sales.map { |s| serialize_sale(s) },
          pagination: {
            current_page: page,
            per_page: per_page,
            total_count: total_count,
            total_pages: (total_count.to_f / per_page).ceil
          }
        }
      end

      def show
        render json: { sale: serialize_sale(@sale, full: true) }
      end

      def create
        sale = Sale.create_and_process!(
          sale_params.to_h.deep_symbolize_keys,
          user: current_user
        )

        render json: { sale: serialize_sale(sale, full: true), message: "Venta registrada exitosamente." }, status: :created
      rescue StandardError => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      def cancel
        @sale.cancel!(current_user, params[:reason])
        render json: { sale: serialize_sale(@sale, full: true), message: "Venta anulada correctamente." }
      rescue StandardError => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      private

      def set_sale
        @sale = Sale.includes(:user, :sale_payments, sale_items: [:product, :product_presentation, :product_batch]).find(params[:id])
      end

      def sale_params
        params.require(:sale).permit(
          :customer_name,
          :customer_document,
          :document_type,
          :discount,
          :notes,
          items: [
            :product_id,
            :product_presentation_id,
            :quantity,
            :unit_price,
            :discount
          ],
          payments: [
            :payment_method,
            :amount,
            :amount_tendered,
            :change_amount,
            :reference
          ]
        )
      end

      def serialize_sale(sale, full: false)
        data = {
          id: sale.id,
          sale_number: sale.sale_number,
          document_type: sale.document_type,
          series: sale.series,
          number: sale.number,
          customer_name: sale.customer_name,
          customer_document: sale.customer_document,
          subtotal: sale.subtotal.to_f,
          discount: sale.discount.to_f,
          total: sale.total.to_f,
          status: sale.status,
          notes: sale.notes,
          created_at: sale.created_at,
          user: {
            id: sale.user.id,
            name: sale.user.name
          },
          payments: sale.sale_payments.map do |p|
            {
              id: p.id,
              payment_method: p.payment_method,
              amount: p.amount.to_f,
              amount_tendered: p.amount_tendered&.to_f,
              change_amount: p.change_amount&.to_f,
              reference: p.reference
            }
          end
        }

        if full || true
          data[:items] = sale.sale_items.map do |item|
            {
              id: item.id,
              product_id: item.product_id,
              product_name: item.product.name,
              product_image_url: item.product.image.attached? ? Rails.application.routes.url_helpers.rails_blob_url(item.product.image, only_path: true) : nil,
              presentation_name: item.product_presentation&.name || "Unidad",
              quantity: item.quantity.to_f,
              base_quantity: item.base_quantity.to_f,
              unit_price: item.unit_price.to_f,
              subtotal: item.subtotal.to_f,
              discount: item.discount.to_f,
              total: item.total.to_f,
              batch_number: item.product_batch&.batch_number
            }
          end
        end

        data
      end
    end
  end
end
