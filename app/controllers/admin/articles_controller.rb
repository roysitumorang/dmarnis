class Admin::ArticlesController < Admin::BaseController
  before_action :find_article, only: %i[edit update destroy preview]

  def index
    scope = site.articles.includes(:user, :sections, :tags)
    scope = scope.where(id: AssignedSection.where(section_id: params[:section]).select(:article_id)) if params[:section].present?
    query = params[:q].to_s.strip
    scope =
      case params[:filter]
      when "draft" then scope.drafts
      when "tags" then query.present? ? scope.tagged_with(query) : scope
      when "title" then scope.where("articles.title ILIKE ?", "%#{Article.sanitize_sql_like(query)}%")
      else query.present? ? scope.search(query) : scope
      end
    @articles = paginate(scope.order(Arel.sql("articles.published_at DESC NULLS FIRST, articles.id DESC")))
  end

  def new
    @article = site.articles.new(comment_age: site.comment_age, filter: current_user.filter, published_at: Time.current,
                                 sections: [ site.home_section ].compact)
  end

  def create
    @article = site.articles.new(user: current_user)
    save_article("Your article was saved.", :new)
  end

  def edit
    return if params[:version].blank?

    @version = @article.versions.find_by!(version: params[:version])
    @article.assign_attributes(@version.slice(:title, :excerpt, :body, :filter))
  end

  def update = save_article("Your article was updated.", :edit)

  def destroy
    return redirect_to(admin_articles_path, alert: "You can only delete your own articles.") unless site_admin? || @article.user == current_user

    @article.destroy!
    redirect_to admin_articles_path, notice: "\"#{@article.title}\" was deleted.", status: :see_other
  end

  # Shows the saved article in the site's theme, even while it's a draft.
  def preview
    drop = @article.to_liquid(mode: :single)
    render html: PageRenderer.new(site).render(:single, assigns: { "article" => drop, "articles" => [ drop ] }).html_safe, layout: false
  end

  private

  def find_article = @article = site.articles.find(params[:id])

  def save_article(message, template)
    @article.assign_attributes(article_params)
    @article.updater = current_user
    @article.published_at = nil if params[:draft] == "1"
    @article.published_at ||= Time.current if params[:draft] != "1"
    @article.skip_revision = params[:minor_edit] == "1"
    sections = site.sections.where(id: params.dig(:article, :section_ids))

    saved = Article.transaction do
      next false unless @article.save

      @article.sections = sections
      site.touch
      true
    end
    return redirect_to(edit_admin_article_path(@article), notice: message) if saved

    @chosen_section_ids = sections.ids
    render template, status: :unprocessable_content
  end

  def article_params
    params.expect(article: %i[title permalink excerpt body filter published_at comment_age tag_list])
  end
end
