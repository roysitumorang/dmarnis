class Api::V1::Admin::AssetsController < Api::V1::Admin::BaseController
  before_action :find_asset, only: %i[show update destroy]

  def index
    scope = site.assets.with_attached_file
    scope = scope.search(params[:q].strip) if params[:q].present?
    scope = scope.of_kind(params[:kind]) if params[:kind].present?
    render json: present.page(paginate(scope.newest_first, per_page: 24)) { |asset| present.asset_row(asset) }
  end

  def show = render(json: present.asset(@asset))

  # One file per request, as multipart form data.
  def create
    return render_error("Choose a file.", :unprocessable_content) unless params[:file].respond_to?(:original_filename)

    asset = site.assets.new(user: current_user, file: params[:file], title: params[:title].presence, tag_list: params[:tag_list].to_s)
    asset.save ? render(json: present.asset(asset), status: :created) : render_invalid(asset)
  end

  def update
    @asset.update(params.expect(asset: %i[title tag_list])) ? render(json: present.asset(@asset.reload)) : render_invalid(@asset)
  end

  def destroy
    require_ownership_of(@asset)
    return if performed?

    @asset.destroy!
    head :no_content
  end

  private

  def find_asset = @asset = site.assets.find(params[:id])
end
