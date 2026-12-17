module Api
  module V1
    class CashShiftsController < ApplicationController
      def current
        shift = CashShift.current_for(current_user)
        if shift
          render json: {
            open: true,
            shift: serialize_shift(shift)
          }
        else
          render json: {
            open: false,
            shift: nil
          }
        end
      end

      def open
        existing = CashShift.current_for(current_user)
        if existing
          return render json: {
            open: true,
            shift: serialize_shift(existing),
            message: "Ya existe un turno de caja abierto."
          }
        end

        initial_amt = params[:initial_amount].to_d
        shift = CashShift.create!(
          user: current_user,
          initial_amount: initial_amt,
          opened_at: Time.current,
          notes: params[:notes]
        )

        render json: {
          open: true,
          shift: serialize_shift(shift),
          message: "Caja abierta correctamente."
        }, status: :created
      rescue StandardError => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      def close
        shift = CashShift.current_for(current_user)
        unless shift
          return render json: { error: "No hay un turno de caja abierto para cerrar." }, status: :unprocessable_entity
        end

        counted = params[:counted_cash_amount].to_d
        notes = params[:notes]
        shift.close!(counted, notes)

        render json: {
          open: false,
          shift: serialize_shift(shift),
          message: "Caja cerrada correctamente."
        }
      rescue StandardError => e
        render json: { error: e.message }, status: :unprocessable_entity
      end

      def index
        shifts = CashShift.includes(:user).order(opened_at: :desc)
        page = [params[:page].to_i, 1].max
        per_page = [params[:per_page].to_i, 20].max
        total_count = shifts.count
        shifts = shifts.offset((page - 1) * per_page).limit(per_page)

        render json: {
          shifts: shifts.map { |s| serialize_shift(s) },
          pagination: {
            current_page: page,
            per_page: per_page,
            total_count: total_count,
            total_pages: (total_count.to_f / per_page).ceil
          }
        }
      end

      private

      def serialize_shift(shift)
        {
          id: shift.id,
          status: shift.status,
          opened_at: shift.opened_at,
          closed_at: shift.closed_at,
          initial_amount: shift.initial_amount.to_f,
          cash_sales_total: shift.cash_sales_total.to_f,
          yape_plin_sales_total: shift.yape_plin_sales_total.to_f,
          card_sales_total: shift.card_sales_total.to_f,
          total_sales: shift.total_sales.to_f,
          expected_cash_amount: shift.calculate_expected_cash.to_f,
          counted_cash_amount: shift.counted_cash_amount.to_f,
          difference: shift.difference.to_f,
          notes: shift.notes,
          user: {
            id: shift.user.id,
            name: shift.user.name
          }
        }
      end
    end
  end
end
