class Api::V1::Admin::TrashController < Api::V1::Admin::BaseController
  before_action only: %i[update destroy] do
    @article = site.all_articles.trashed.find(params[:id])
    require_ownership_of(@article)
  end

  def index
    Article.purge_trash(site)
    scope = site.all_articles.trashed.includes(:user).order(deleted_at: :desc)
    render json: present.page(paginate(scope)) { |article| present.trashed(article) }.merge(days: Article::TRASH_DAYS)
  end

  def update
    @article.restore!
    render json: { id: @article.id }
  end

  def destroy
    @article.destroy!
    head :no_content
  end
end
