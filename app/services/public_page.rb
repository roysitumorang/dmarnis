# Turns a dispatched address into everything the client needs to draw it.
class PublicPage
  # The same data for an article that isn't public yet.
  def self.preview(site, article)
    present = PublicPresenter.new(site)
    { type: :single, meta: { title: article.title, noindex: true }, site: present.site, section: nil, article: present.full(article) }
  end

  def initialize(site, result, path:, base_url:, params: {})
    @site = site
    @result = result
    @path = path
    @base_url = base_url
    @params = params
    @present = PublicPresenter.new(site)
  end

  def to_h
    body = send(:"show_#{@result.action}", *@result.args)
    return body if @type == :redirect

    meta = PageMeta.new(@site, base_url: @base_url, path: "/#{@path}", type: @type, section: @section, article: @article).to_h
    { type: @type, meta:, site: @present.site(@section), section: (@present.section(@section) if @section), **body }
  end

  private

  def show_error(*)
    @type = :error
    @article = @section = nil
    {}
  end

  # Feeds have their own controller.
  alias show_comments_feed show_error
  alias show_changes_feed show_error

  def show_redirect(location)
    @type = :redirect
    { type: :redirect, location: }
  end

  def show_list
    @type = :list
    @section = @result.section
    { articles: summaries(@section.ordered_articles.limit(@section.articles_per_page)) }
  end

  def show_page(permalink = nil)
    @section = @result.section
    pages = @section.ordered_articles.select(:id, :title, :permalink).to_a
    chosen = permalink ? pages.find { |page| page.permalink == permalink } : pages.first
    return show_error unless chosen

    @type = :page
    @article = @section.articles.find(chosen.id)
    { article: @present.full(@article),
      pages: pages.each_with_index.map { |page, index| { title: page.title, url: @section.url_path(index.zero? ? nil : page.permalink), current: page.id == chosen.id } } }
  end

  def show_archives(year = nil, month = nil)
    @type = :archive
    @section = @result.section
    now = Time.now.utc
    year, month = year ? [ year.to_i, (month || 1).to_i ] : [ now.year, now.month ]
    { year:, month:, articles: summaries(@section.articles.published.in_month(year, month).newest_first) }
  end

  def show_tags(*names)
    @type = :tag
    scope = names.empty? ? Article.none : @site.articles.published.tagged_with(names).newest_first.limit(@site.articles_per_page)
    { tags: names, articles: summaries(scope) }
  end

  def show_search
    @type = :search
    query = @params[:q].to_s.first(200)
    scope = @site.articles.published
    scope = query.blank? ? scope.none : scope.search(query)
    page = Paginator.new(scope.newest_first.includes(:user, :tags), page: @params[:page], per_page: @site.articles_per_page)
    link = ->(number) { @site.search_url(query, number) if number }
    { query:, total: page.total, previous_url: link[page.previous_page], next_url: link[page.next_page], articles: page.map { |article| @present.summary(article) } }
  end

  def show_single(params)
    @article = @site.find_article(**params) or return show_error
    @type = :single
    { article: @present.full(@article) }
  end

  # Where a visitor lands after commenting.
  def show_comment(params, _id)
    body = show_single(params)
    @type == :error ? body : body.merge(notice: :comment_received)
  end

  def show_comments(params)
    article = @site.find_article(**params) or return show_error
    show_redirect("#{@site.article_path(article)}#comments")
  end

  def summaries(scope) = scope.includes(:user, :tags).map { |article| @present.summary(article) }
end
