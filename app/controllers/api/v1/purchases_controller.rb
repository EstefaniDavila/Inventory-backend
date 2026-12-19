module Api
  module V1
    class PurchasesController < ApplicationController
      include Paginatable
      before_action :set_purchase, only: [:show, :update, :destroy, :confirm, :cancel]

      def index
        purchases = Purchase.includes(:company, :user, purchase_items: [:product, :product_presentation]).all
        purchases = purchases.search_query(params[:search]) if params[:search].present?
        purchases = purchases.by_status(params[:status]) if params[:status].present?
        if params[:date_from].present?
          purchases = purchases.where("purchase_date >= ?", params[:date_from].to_date)
        end
        if params[:date_to].present?
          purchases = purchases.where("purchase_date <= ?", params[:date_to].to_date)
        end
        purchases = purchases.order(purchase_date: :desc, id: :desc)

        paged, meta = paginate_relation(purchases, default_per_page: 10)

        render json: {
          purchases: paged.map { |p| format_purchase(p) },
          pagination: meta
        }, status: :ok
      end

      def show
        render json: { purchase: format_purchase(@purchase) }, status: :ok
      end

      def create
        @purchase = Purchase.new(purchase_params)
        @purchase.user = current_user
        @purchase.status = "draft"
        @purchase.calculate_totals!

        if @purchase.save
          render json: { purchase: format_purchase(@purchase), message: "Compra registrada en borrador exitosamente" }, status: :created
        else
          render json: { errors: @purchase.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def update
        if @purchase.status != "draft"
          return render json: { error: "Solo se pueden modificar compras en estado borrador" }, status: :unprocessable_entity
        end

        @purchase.assign_attributes(purchase_params)
        @purchase.calculate_totals!

        if @purchase.save
          render json: { purchase: format_purchase(@purchase), message: "Compra actualizada exitosamente" }, status: :ok
        else
          render json: { errors: @purchase.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def destroy
        if @purchase.status != "draft"
          return render json: { error: "No se puede eliminar una compra confirmada o cancelada. Utilice la opción de anulación/cancelación." }, status: :unprocessable_entity
        end

        @purchase.destroy
        render json: { message: "Compra borrador eliminada exitosamente" }, status: :ok
      end

      # POST /api/v1/purchases/:id/confirm
      def confirm
        @purchase.confirm!(current_user)
        render json: { message: "Compra confirmada exitosamente. Stock y lotes actualizados.", purchase: format_purchase(@purchase.reload) }, status: :ok
      rescue StandardError => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      # POST /api/v1/purchases/:id/cancel
      def cancel
        reason = params[:reason]
        @purchase.cancel!(current_user, reason)
        render json: { message: "Compra cancelada exitosamente. Movimientos revertidos.", purchase: format_purchase(@purchase.reload) }, status: :ok
      rescue StandardError => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      private

      def set_purchase
        @purchase = Purchase.includes(:company, :user, purchase_items: [:product, :product_presentation]).find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Compra no encontrada" }, status: :not_found
      end

      def purchase_params
        params.require(:purchase).permit(
          :company_id,
          :document_type,
          :series,
          :number,
          :purchase_date,
          :discount,
          :notes,
          purchase_items_attributes: [
            :id,
            :product_id,
            :product_presentation_id,
            :quantity,
            :unit_cost,
            :batch_number,
            :expiration_date,
            :_destroy
          ]
        )
      end

      def format_purchase(p)
        {
          id: p.id,
          company_id: p.company_id,
          company: {
            id: p.company.id,
            ruc: p.company.ruc,
            business_name: p.company.business_name,
            trade_name: p.company.trade_name
          },
          user_id: p.user_id,
          user_name: p.user&.name,
          document_type: p.document_type,
          series: p.series,
          number: p.number,
          purchase_date: p.purchase_date,
          subtotal: p.subtotal.to_f,
          discount: p.discount.to_f,
          total: p.total.to_f,
          notes: p.notes,
          status: p.status,
          created_at: p.created_at,
          updated_at: p.updated_at,
          purchase_items: p.purchase_items.map do |item|
            {
              id: item.id,
              product_id: item.product_id,
              product_name: item.product&.name,
              product_code: item.product&.internal_code,
              base_unit: item.product&.base_unit,
              product_presentation_id: item.product_presentation_id,
              presentation_name: item.product_presentation&.name,
              quantity_in_base_units: item.product_presentation&.quantity_in_base_units.to_f,
              quantity: item.quantity.to_f,
              base_quantity: item.base_quantity.to_f,
              unit_cost: item.unit_cost.to_f,
              cost_per_base_unit: item.cost_per_base_unit.to_f,
              subtotal: item.subtotal.to_f,
              batch_number: item.batch_number,
              expiration_date: item.expiration_date
            }
          end
        }
      end
    end
  end
end
