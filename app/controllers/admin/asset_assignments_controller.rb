class Admin::AssetAssignmentsController < Admin::BaseController
  before_action { @article = site.articles.find(params[:article_id]) }

  def create
    assignment = @article.assigned_assets.new(asset: site.assets.find(params[:asset_id]), label: params[:label].presence)
    finish(assignment.save ? { notice: "Asset attached." } : { alert: sentence_for(assignment) })
  end

  def update
    assignment.update!(label: params[:label].presence)
    finish(notice: "Label saved.")
  end

  def destroy
    assignment.destroy!
    finish(notice: "Asset detached.")
  end

  private

  def assignment = @assignment ||= @article.assigned_assets.find_by!(asset_id: params[:asset_id])

  def finish(flash)
    site.touch
    redirect_to edit_admin_article_path(@article), **flash, status: :see_other
  end
end
