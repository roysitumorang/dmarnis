class Admin::AssetsController < Admin::BaseController
  before_action :find_asset, only: %i[edit update destroy]

  def index
    scope = site.assets.with_attached_file.includes(:tags)
    scope = scope.search(params[:q].strip) if params[:q].present?
    scope = scope.of_kind(params[:kind]) if params[:kind].present?
    @assets = paginate(scope.newest_first, per_page: 24)
  end

  def new; end

  def create
    files = Array(params[:files]).compact_blank
    attributes = { user: current_user, tag_list: params[:tag_list].to_s }
    attributes[:title] = params[:title].presence if files.one?
    Asset.transaction { files.each { |file| site.assets.create!(file:, **attributes) } }
    return redirect_to(new_admin_asset_path, alert: "Choose at least one file.") if files.empty?

    redirect_to admin_assets_path, notice: "#{helpers.pluralize(files.size, 'file')} uploaded."
  rescue ActiveRecord::RecordInvalid => e
    redirect_to new_admin_asset_path, alert: sentence_for(e.record)
  end

  def edit; end

  def update
    if @asset.update(params.expect(asset: %i[title tag_list]))
      redirect_to admin_assets_path, notice: "\"#{@asset.title}\" was updated."
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    return redirect_to(admin_assets_path, alert: "You can only delete your own files.") unless site_admin? || @asset.user == current_user

    @asset.destroy!
    redirect_to admin_assets_path, notice: "The file was deleted.", status: :see_other
  end

  private

  def find_asset = @asset = site.assets.find(params[:id])
end
