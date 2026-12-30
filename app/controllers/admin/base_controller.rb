# Members of a site can write articles, moderate comments and upload assets.
# Everything else needs a site administrator, and managing sites needs a global one.
class Admin::BaseController < ApplicationController
  layout "admin"
  before_action :require_login
  helper_method :current_user, :site_admin?, :can_remove?

  rescue_from ActiveRecord::RecordNotFound, with: :not_found

  private

  def current_user = Current.user
  def site_admin? = current_user.admin_of?(site)

  def can_remove?(record) = site_admin? || record.user == current_user

  def require_login
    return if resume_session

    session[:return_to] = request.fullpath if request.get?
    redirect_to account_login_path
  end

  def require_site_admin
    deny("Only site administrators can do that.") unless site_admin?
  end

  def require_global_admin
    deny("Only global administrators can do that.") unless current_user.admin?
  end

  def deny(message) = redirect_to(admin_root_path, alert: message)

  def paginate(scope, per_page: 30) = Paginator.new(scope, page: params[:page], per_page:)
  def sentence_for(record) = record.errors.full_messages.to_sentence
end
