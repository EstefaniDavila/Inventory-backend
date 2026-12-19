module Api
  module V1
    class CompaniesController < ApplicationController
      include Paginatable
      before_action :set_company, only: [:show, :update, :destroy]

      def index
        companies = Company.suppliers
        companies = companies.search_query(params[:search]) if params[:search].present?
        if params[:active].present?
          companies = companies.where(active: ActiveModel::Type::Boolean.new.cast(params[:active]))
        end
        companies = companies.order(:business_name)

        paged, meta = paginate_relation(companies, default_per_page: 10)
        render json: { companies: paged, pagination: meta }, status: :ok
      end

      def show
        render json: { company: @company }, status: :ok
      end

      def create
        company = Company.new(company_params)
        company.is_supplier = true if company.is_supplier.nil?

        if company.save
          render json: { company: company, message: "Proveedor registrado exitosamente" }, status: :created
        else
          render json: { errors: company.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def update
        if @company.update(company_params)
          render json: { company: @company, message: "Proveedor actualizado exitosamente" }, status: :ok
        else
          render json: { errors: @company.errors.full_messages }, status: :unprocessable_entity
        end
      end

      def destroy
        @company.soft_delete
        render json: { message: "Proveedor desactivado exitosamente", company: @company }, status: :ok
      end

      private

      def set_company
        @company = Company.suppliers.find(params[:id])
      rescue ActiveRecord::RecordNotFound
        render json: { error: "Proveedor no encontrado" }, status: :not_found
      end

      def company_params
        params.require(:company).permit(
          :ruc,
          :business_name,
          :trade_name,
          :contact_name,
          :phone,
          :email,
          :address,
          :is_supplier,
          :active
        )
      end
    end
  end
end
