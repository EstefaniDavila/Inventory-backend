module Api
  module V1
    class BrandsController < ApplicationController
      before_action :set_brand, only: [:show, :update, :destroy]

      def index
        brands = Brand.all
        brands = brands.search(params[:search]) if params[:search].present?
        brands = brands.where(active: ActiveModel::Type::Boolean.new.cast(params[:active])) if params[:active].present?
        brands = brands.order(:name)

        render json: {
          brands: brands.as_json(
            methods: [:products_count],
            only: [:id, :name, :description, :active, :created_at, :updated_at]
          )
        }, status: :ok
      end

      def show
        render json: { brand: @brand }, status: :ok
      end

      def create
        brand = Brand.new(brand_params)
        if brand.save
          render json: { brand: brand, message: "Marca creada exitosamente" }, status: :created
        else
          render json: { errors: brand.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def update
        if @brand.update(brand_params)
          render json: { brand: @brand, message: "Marca actualizada exitosamente" }, status: :ok
        else
          render json: { errors: @brand.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def destroy
        @brand.update(active: false)
        render json: { message: "Marca desactivada exitosamente", brand: @brand }, status: :ok
      end

      private

      def set_brand
        @brand = Brand.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Marca no encontrada" }, status: :not_found
      end

      def brand_params
        params.require(:brand).permit(:name, :description, :active)
      end
    end
  end
end