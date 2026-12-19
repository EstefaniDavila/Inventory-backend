module Api
  module V1
    class ExpensesController < ApplicationController
      include Paginatable

      before_action :set_expense, only: [ :destroy ]

      # GET /api/v1/expenses
      def index
        expenses_rel = Expense.includes(:user).active
        expenses_rel = expenses_rel.by_date_range(params[:date_from], params[:date_to])
        expenses_rel = expenses_rel.where(category: params[:category]) if params[:category].present?

        purchases_rel = Purchase.includes(:company, :user).where(status: "confirmed")
        purchases_rel = purchases_rel.where("purchase_date >= ?", params[:date_from]) if params[:date_from].present?
        purchases_rel = purchases_rel.where("purchase_date <= ?", params[:date_to]) if params[:date_to].present?

        if params[:search].present?
          tokens = params[:search].to_s.strip.split(/\s+/)
          tokens.each do |tok|
            pattern = "%#{ActiveRecord::Base.sanitize_sql_like(tok)}%"
            expenses_rel = expenses_rel.where("description ILIKE :p OR notes ILIKE :p OR category ILIKE :p OR payment_method ILIKE :p", p: pattern)
            purchases_rel = purchases_rel.left_joins(:company).where(
              "companies.business_name ILIKE :p OR purchases.series ILIKE :p OR purchases.number ILIKE :p OR purchases.notes ILIKE :p OR purchases.document_type ILIKE :p",
              p: pattern
            )
          end
        end

        type_filter = params[:type_filter].presence || "all"

        filtered_op_sum = type_filter == "purchases" ? 0.0 : expenses_rel.sum(:amount).to_f
        filtered_pur_sum = type_filter == "operational" ? 0.0 : purchases_rel.sum(:total).to_f

        category_totals = {}
        unless type_filter == "purchases"
          expenses_rel.group(:category).sum(:amount).each do |cat, amt|
            category_totals[cat] = amt.to_f.round(2)
          end
        end
        if type_filter != "operational" && filtered_pur_sum > 0
          category_totals["Compra de mercadería"] = filtered_pur_sum.round(2)
        end

        daily_map = Hash.new { |h, k| h[k] = { date: k, operational: 0.0, purchases: 0.0, total: 0.0 } }
        unless type_filter == "purchases"
          expenses_rel.group(:expense_date).sum(:amount).each do |dt, amt|
            next unless dt
            key = dt.to_s
            val = amt.to_f
            daily_map[key][:operational] += val
            daily_map[key][:total] += val
          end
        end
        unless type_filter == "operational"
          purchases_rel.group(:purchase_date).sum(:total).each do |dt, amt|
            next unless dt
            key = dt.to_s
            val = amt.to_f
            daily_map[key][:purchases] += val
            daily_map[key][:total] += val
          end
        end
        daily_totals = daily_map.values.sort_by { |d| d[:date] }.reverse.map do |d|
          {
            date: d[:date],
            operational: d[:operational].round(2),
            purchases: d[:purchases].round(2),
            total: d[:total].round(2)
          }
        end

        today = Time.zone.today
        month_start = today.beginning_of_month
        all_active_expenses = Expense.active
        all_confirmed_purchases = Purchase.where(status: "confirmed")

        today_op = all_active_expenses.where(expense_date: today).sum(:amount).to_f
        today_pur = all_confirmed_purchases.where(purchase_date: today).sum(:total).to_f
        month_op = all_active_expenses.where(expense_date: month_start..today.end_of_month).sum(:amount).to_f
        month_pur = all_confirmed_purchases.where(purchase_date: month_start..today.end_of_month).sum(:total).to_f

        summary_payload = {
          today_operational: today_op.round(2),
          today_purchases: today_pur.round(2),
          today_total: (today_op + today_pur).round(2),
          month_operational: month_op.round(2),
          month_purchases: month_pur.round(2),
          month_total: (month_op + month_pur).round(2),
          filtered_operational: filtered_op_sum.round(2),
          filtered_purchases: filtered_pur_sum.round(2),
          filtered_total: (filtered_op_sum + filtered_pur_sum).round(2)
        }

        if params[:page].present? || params[:per_page].present? || params[:pageSize].present?
          tuples = []
          unless type_filter == "purchases"
            expenses_rel.pluck(:id, :expense_date, :created_at).each do |id, dt, cat|
              tuples << { kind: "operational", id: id, date: dt.to_s, ts: cat&.to_f || 0.0 }
            end
          end
          unless type_filter == "operational"
            purchases_rel.pluck(:id, :purchase_date, :created_at).each do |id, dt, cat|
              tuples << { kind: "purchase", id: id, date: dt.to_s, ts: cat&.to_f || 0.0 }
            end
          end
          tuples.sort_by! { |t| [ t[:date], t[:ts], t[:id] ] }.reverse!

          page = [ (params[:page] || 1).to_i, 1 ].max
          raw_per = (params[:per_page] || params[:pageSize] || 10).to_i
          per_page = raw_per.clamp(1, 500)
          total_count = tuples.size
          total_pages = total_count.zero? ? 1 : (total_count.to_f / per_page).ceil
          page_tuples = tuples.slice((page - 1) * per_page, per_page) || []

          op_ids = page_tuples.select { |t| t[:kind] == "operational" }.map { |t| t[:id] }
          pur_ids = page_tuples.select { |t| t[:kind] == "purchase" }.map { |t| t[:id] }

          op_map = Expense.includes(:user).where(id: op_ids).index_by(&:id)
          pur_map = Purchase.includes(:company, :user).where(id: pur_ids).index_by(&:id)

          items = page_tuples.filter_map do |t|
            if t[:kind] == "operational"
              e = op_map[t[:id]]
              e ? format_expense(e).merge(kind: "operational") : nil
            else
              p = pur_map[t[:id]]
              p ? format_purchase_expense(p).merge(kind: "purchase") : nil
            end
          end

          render json: {
            items: items,
            pagination: {
              current_page: page,
              per_page: per_page,
              total_count: total_count,
              total_pages: total_pages
            },
            category_totals: category_totals,
            daily_totals: daily_totals,
            summary: summary_payload
          }, status: :ok
        else
          expenses = type_filter == "purchases" ? [] : expenses_rel.order(expense_date: :desc, created_at: :desc).map { |e| format_expense(e) }
          purchases = type_filter == "operational" ? [] : purchases_rel.order(purchase_date: :desc, created_at: :desc).map { |p| format_purchase_expense(p) }

          render json: {
            expenses: expenses,
            purchases: purchases,
            category_totals: category_totals,
            daily_totals: daily_totals,
            summary: summary_payload
          }, status: :ok
        end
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
