module Api
  module V1
    class CategoriesController < ApplicationController
      include Paginatable
      before_action :set_category, only: [:show, :update, :destroy]

      def index
        categories = Category.all
        categories = categories.search(params[:search]) if params[:search].present?
        categories = categories.where(active: ActiveModel::Type::Boolean.new.cast(params[:active])) if params[:active].present?
        categories = categories.order(:name)

        paged, meta = paginate_relation(categories, default_per_page: 10)
        counts = Product.where(category_id: paged.map(&:id)).group(:category_id).count

        render json: {
          categories: paged.map do |c|
            {
              id: c.id,
              name: c.name,
              description: c.description,
              active: c.active,
              products_count: counts[c.id] || 0,
              created_at: c.created_at,
              updated_at: c.updated_at
            }
          end,
          pagination: meta
        }, status: :ok
      end

      def show
        render json: { category: @category }, status: :ok
      end

      def create
        category = Category.new(category_params)
        if category.save
          render json: { category: category, message: "Categoría creada exitosamente" }, status: :created
        else
          render json: { errors: category.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def update
        if @category.update(category_params)
          render json: { category: @category, message: "Categoría actualizada exitosamente" }, status: :ok
        else
          render json: { errors: @category.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def destroy
        # Desactivación lógica preferida
        if @category.products.exists?
          @category.update(active: false)
          render json: { message: "Categoría desactivada porque contiene productos vinculados", category: @category }, status: :ok
        else
          @category.update(active: false)
          render json: { message: "Categoría desactivada exitosamente", category: @category }, status: :ok
        end
      end

      private

      def set_category
        @category = Category.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Categoría no encontrada" }, status: :not_found
      end

      def category_params
        params.require(:category).permit(:name, :description, :active)
      end
    end
  end
end