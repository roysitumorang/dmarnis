class Api::V1::Admin::SitesController < Api::V1::Admin::BaseController
  before_action :require_global_admin
  before_action :find_record, only: %i[show update destroy]

  def index
    scope = Site.kept.order(:id)
    if params[:q].present?
      scope = scope.where("host ILIKE :like OR title ILIKE :like", like: "%#{Site.sanitize_sql_like(params[:q])}%")
    end
    render json: present.page(paginate(scope)) { |record| present.site(record) }
  end

  def show = render(json: present.site(@record))

  def create
    record = Site.new(site_params)
    record.save ? render(json: present.site(record), status: :created) : render_invalid(record)
  end

  def update
    @record.update(site_params) ? render(json: present.site(@record)) : render_invalid(@record)
  end

  # Takes everything in the site offline, so the host name has to be sent along.
  def destroy
    return render_error("You can't delete the site you're using.", :forbidden) if @record == site
    return render_error("Type the host name to confirm.", :unprocessable_content) if params[:confirm_host] != @record.host

    @record.trash!
    head :no_content
  end

  private

  def find_record = @record = Site.kept.find(params[:id])
  def site_params = params.expect(site: %i[title subtitle host email timezone])
end
