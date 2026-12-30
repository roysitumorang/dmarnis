class Admin::SitesController < Admin::BaseController
  before_action :require_global_admin
  before_action :find_record, only: %i[edit update destroy]

  def index
    scope = Site.order(:id)
    if params[:q].present?
      like = "%#{Site.sanitize_sql_like(params[:q])}%"
      scope = scope.where("host ILIKE :like OR title ILIKE :like", like:)
    end
    @sites = paginate(scope)
  end

  def new = @record = Site.new

  def create
    @record = Site.new(site_params)
    return redirect_to(admin_sites_path, notice: "#{@record.host} was created.") if @record.save

    render :new, status: :unprocessable_content
  end

  def edit; end

  def update
    return redirect_to(admin_sites_path, notice: "#{@record.host} was updated.") if @record.update(site_params)

    render :edit, status: :unprocessable_content
  end

  def destroy
    return redirect_to(admin_sites_path, alert: "You can't delete the site you're using.") if @record == site
    return redirect_to(edit_admin_site_path(@record), alert: "Type the host name to confirm.") if params[:confirm_host] != @record.host

    @record.destroy!
    redirect_to admin_sites_path, notice: "#{@record.host} was deleted.", status: :see_other
  end

  private

  def find_record = @record = Site.find(params[:id])
  def site_params = params.expect(site: %i[title subtitle host email timezone])
end
