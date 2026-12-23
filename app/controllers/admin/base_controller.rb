module Admin
  # 管理画面の共通処理。管理者（users.admin = true）だけが使える。
  # 管理者でない人には管理画面があること自体を見せないよう 404 にする。
  class BaseController < ApplicationController
    before_action :authenticate_user!
    before_action :require_admin!

    PER_PAGE = 50

    private

    def require_admin!
      raise ActionController::RoutingError, "Not Found" unless current_user.admin?
    end

    # gem を使わない簡単なページ送り（?page=2）
    def paginate(scope)
      @page = [params[:page].to_i, 1].max
      @total = scope.count
      @last_page = [(@total.to_f / PER_PAGE).ceil, 1].max
      scope.offset((@page - 1) * PER_PAGE).limit(PER_PAGE)
    end

    def search_term
      params[:q].to_s.strip
    end

    def like(term)
      "%#{ActiveRecord::Base.sanitize_sql_like(term)}%"
    end
  end
end
