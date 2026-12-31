# Attaches an asset to an article (or relabels it) and detaches it.
class Api::V1::Admin::AssetAssignmentsController < Api::V1::Admin::BaseController
  before_action do
    @article = site.articles.find(params[:article_id])
    @asset = site.assets.find(params[:id])
  end

  def update
    @article.assigned_assets.find_or_initialize_by(asset: @asset).update!(label: params[:label].presence)
    site.touch
    head :no_content
  end

  def destroy
    @article.assigned_assets.find_by!(asset: @asset).destroy!
    site.touch
    head :no_content
  end
end
