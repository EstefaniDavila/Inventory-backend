module Api
  module V1
    class ExpensesController < ApplicationController
      before_action :set_expense, only: [ :destroy ]

      # GET /api/v1/expenses
      def index
        expenses = Expense.includes(:user).active
        expenses = expenses.by_date_range(params[:date_from], params[:date_to])
        expenses = expenses.where(category: params[:category]) if params[:category].present?
        if params[:search].present?
          pattern = "%#{params[:search].to_s.strip}%"
          expenses = expenses.where("description ILIKE :p OR notes ILIKE :p OR category ILIKE :p", p: pattern)
        end
        expenses = expenses.order(expense_date: :desc, created_at: :desc)

        purchases = Purchase.includes(:company, :user).where(status: "confirmed")
        purchases = purchases.where("purchase_date >= ?", params[:date_from]) if params[:date_from].present?
        purchases = purchases.where("purchase_date <= ?", params[:date_to]) if params[:date_to].present?
        if params[:search].present?
          pattern = "%#{params[:search].to_s.strip}%"
          purchases = purchases.joins(:company).where(
            "companies.business_name ILIKE :p OR purchases.series ILIKE :p OR purchases.number ILIKE :p OR purchases.notes ILIKE :p",
            p: pattern
          )
        end
        purchases = purchases.order(purchase_date: :desc, created_at: :desc)

        today = Time.zone.today
        month_start = today.beginning_of_month

        all_active_expenses = Expense.active
        all_confirmed_purchases = Purchase.where(status: "confirmed")

        today_op = all_active_expenses.where(expense_date: today).sum(:amount).to_f
        today_pur = all_confirmed_purchases.where(purchase_date: today).sum(:total).to_f
        month_op = all_active_expenses.where(expense_date: month_start..today.end_of_month).sum(:amount).to_f
        month_pur = all_confirmed_purchases.where(purchase_date: month_start..today.end_of_month).sum(:total).to_f

        render json: {
          expenses: expenses.map { |e| format_expense(e) },
          purchases: purchases.map { |p| format_purchase_expense(p) },
          summary: {
            today_operational: today_op.round(2),
            today_purchases: today_pur.round(2),
            today_total: (today_op + today_pur).round(2),
            month_operational: month_op.round(2),
            month_purchases: month_pur.round(2),
            month_total: (month_op + month_pur).round(2)
          }
        }, status: :ok
      end

      # POST /api/v1/expenses
      def create
        expense = Expense.new(expense_params)
        expense.user = current_user
        expense.expense_date ||= Time.zone.today

        if expense.save
          render json: { expense: format_expense(expense), message: "Gasto operativo registrado exitosamente" }, status: :created
        else
          render json: { errors: expense.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/expenses/:id
      def destroy
        @expense.update!(active: false)
        render json: { message: "Gasto eliminado correctamente" }, status: :ok
      end

      private

      def set_expense
        @expense = Expense.active.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Gasto no encontrado" }, status: :not_found
      end

      def expense_params
        params.require(:expense).permit(:description, :category, :amount, :expense_date, :payment_method, :notes)
      end

      def format_expense(e)
        {
          id: e.id,
          description: e.description,
          category: e.category,
          amount: e.amount.to_f,
          expense_date: e.expense_date,
          payment_method: e.payment_method,
          notes: e.notes,
          user_name: e.user&.name,
          created_at: e.created_at
        }
      end

      def format_purchase_expense(p)
        doc_label = [ p.document_type&.capitalize, [ p.series, p.number ].compact.reject(&:blank?).join("-") ].reject(&:blank?).join(" ")
        {
          id: p.id,
          description: "Compra a #{p.company&.business_name || 'Proveedor'}",
          category: "Compra de mercadería",
          amount: p.total.to_f,
          expense_date: p.purchase_date,
          document_label: doc_label.presence || "Compra ##{p.id}",
          notes: p.notes,
          user_name: p.user&.name,
          created_at: p.created_at
        }
      end
    end
  end
end
