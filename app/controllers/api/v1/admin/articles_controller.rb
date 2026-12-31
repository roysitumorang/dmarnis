class Api::V1::Admin::ArticlesController < Api::V1::Admin::BaseController
  before_action :find_article, only: %i[show update destroy preview]

  def index
    scope = site.articles.includes(:user, :sections)
    scope = scope.where(id: AssignedSection.where(section_id: params[:section]).select(:article_id)) if params[:section].present?
    query = params[:q].to_s.strip
    scope =
      case params[:filter]
      when "draft" then scope.drafts
      when "tags" then query.present? ? scope.tagged_with(query) : scope
      when "title" then scope.where("articles.title ILIKE ?", "%#{Article.sanitize_sql_like(query)}%")
      else query.present? ? scope.search(query) : scope
      end
    ordered = params[:sort] == "views" ? scope.most_viewed_first : scope.order(Arel.sql("articles.published_at DESC NULLS FIRST, articles.id DESC"))
    articles = paginate(ordered)
    views = ArticleView.where(article_id: articles.map(&:id)).totals
    render json: present.page(articles) { |article| present.article_row(article, views: views.fetch(article.id, 0)) }
  end

  def show = render(json: present.article(@article))

  def create
    @article = site.articles.new(user: current_user)
    save_article(:created)
  end

  def update = save_article(:ok)

  def destroy
    require_ownership_of(@article)
    return if performed?

    @article.trash!
    head :no_content
  end

  # What the public page would look like, even while it's a draft.
  def preview = render(json: PublicPage.preview(site, @article))

  private

  def find_article = @article = site.articles.find(params[:id])

  # "draft" unpublishes, "minor_edit" skips the revision, and "autosave_id" is the
  # unsaved copy this save makes unnecessary.
  def save_article(status)
    fields = params.expect(article: [ *Autosave::FIELDS, section_ids: [] ])
    section_ids = fields.delete(:section_ids)
    @article.assign_attributes(fields)
    @article.updater = current_user
    @article.published_at = nil if params[:draft] == true
    @article.published_at ||= Time.current if params[:draft] != true
    @article.skip_revision = params[:minor_edit] == true

    saved = Article.transaction do
      next false unless @article.save

      @article.sections = site.sections.where(id: section_ids) if section_ids
      @article.claim_addresses!
      site.autosaves.where(id: params[:autosave_id], user: current_user).delete_all
      site.touch
      true
    end
    saved ? render(json: present.article(@article.reload), status:) : render_invalid(@article)
  end
end
