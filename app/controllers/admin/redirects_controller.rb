class Admin::RedirectsController < Admin::BaseController
  before_action :require_site_admin

  def index = @redirects = site.redirects.order(:id)

  def create
    redirect = site.redirects.new(params.expect(redirect: %i[source target]))
    if redirect.save
      redirect_to admin_redirects_path, notice: "The redirect was added."
    else
      redirect_to admin_redirects_path, alert: sentence_for(redirect)
    end
  end

  def destroy
    site.redirects.find(params[:id]).destroy!
    redirect_to admin_redirects_path, notice: "The redirect was removed.", status: :see_other
  end
end
