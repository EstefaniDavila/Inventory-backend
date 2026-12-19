module Paginatable
  extend ActiveSupport::Concern

  private

  def paginate_relation(relation, default_per_page: 10)
    per_page_param = params[:per_page].presence || params[:pageSize].presence
    paginate_requested = params[:page].present? || per_page_param.present?

    page = [ params[:page].to_i, 1 ].max
    per_page = [ [ (per_page_param || default_per_page).to_i, 1 ].max, 500 ].min

    total_count = relation.is_a?(ActiveRecord::Relation) ? relation.count(:all) : relation.size
    total_count = total_count.size if total_count.is_a?(Hash)

    if paginate_requested
      records = if relation.is_a?(ActiveRecord::Relation)
                  relation.offset((page - 1) * per_page).limit(per_page)
                else
                  relation.slice((page - 1) * per_page, per_page) || []
                end
      eff_per_page = per_page
    else
      records = relation
      eff_per_page = [ total_count, 1 ].max
      page = 1
    end

    total_pages = paginate_requested ? [ (total_count.to_f / eff_per_page).ceil, 1 ].max : 1

    meta = {
      current_page: page,
      per_page: eff_per_page,
      total_count: total_count,
      total_pages: total_pages
    }

    [ records, meta ]
  end
end
