# Members of a site can write articles, moderate comments and upload assets.
# Everything else needs a site administrator, and managing sites needs a global one.
class Api::V1::Admin::BaseController < ApplicationController
  before_action :require_login
  # Credits every change to the person logged in, all or nothing per request.
  around_action :act_as_current_user, unless: -> { request.get? || request.head? }

  private

  def act_as_current_user(&) = Audit.as(current_user, &)

  def present = @present ||= AdminPresenter.new(site, current_user)
  def site_admin? = current_user.admin_of?(site)

  def require_login
    render_error "Log in first.", :unauthorized unless resume_session
  end

  def require_site_admin
    render_error "Only site administrators can do that.", :forbidden unless site_admin?
  end

  def require_global_admin
    render_error "Only global administrators can do that.", :forbidden unless current_user.admin?
  end

  def require_ownership_of(record)
    render_error "You can only remove or restore your own.", :forbidden unless present.can_remove?(record)
  end

  def paginate(scope, per_page: 30) = Paginator.new(scope, page: params[:page], per_page:)
end
