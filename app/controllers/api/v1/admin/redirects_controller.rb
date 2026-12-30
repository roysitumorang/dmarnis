class Api::V1::Admin::RedirectsController < Api::V1::Admin::BaseController
  before_action :require_site_admin

  def index = render(json: site.redirects.order(:id).map { |redirect| present.redirect(redirect) })

  def create
    redirect = site.redirects.new(params.expect(redirect: %i[source target]))
    redirect.save ? render(json: present.redirect(redirect), status: :created) : render_invalid(redirect)
  end

  def destroy
    site.redirects.find(params[:id]).destroy!
    head :no_content
  end
end
