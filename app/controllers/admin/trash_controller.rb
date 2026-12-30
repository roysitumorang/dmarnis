class Admin::TrashController < Admin::BaseController
  before_action :find_article, only: %i[update destroy]

  def index
    Article.purge_trash(site)
    @articles = paginate(site.all_articles.trashed.includes(:user).order(deleted_at: :desc))
  end

  def update
    @article.restore!
    redirect_to edit_admin_article_path(@article), notice: "\"#{@article.title}\" is back."
  end

  def destroy
    @article.destroy!
    redirect_to admin_trash_index_path, notice: "\"#{@article.title}\" was deleted for good.", status: :see_other
  end

  private

  def find_article
    @article = site.all_articles.trashed.find(params[:id])
    redirect_to admin_trash_index_path, alert: "You can only change your own articles." unless can_remove?(@article)
  end
end
