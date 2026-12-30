# Serves every public page. Rendered pages are cached per site and path; saving
# any content touches the site, which moves all its pages to new cache keys.
class PublicController < ApplicationController
  include PublicPages

  # Age-based changes (comments closing, a new month) appear within this time.
  CACHE_TTL = 5.minutes
  CACHED = %i[list page single archives tags comments_feed changes_feed].freeze

  def show
    @result = Dispatcher.call(site, params[:path])
    return cached { dispatch_result } if CACHED.include?(@result.action)

    dispatch_result
  end

  private

  def dispatch_result = send(:"show_#{@result.action}", *@result.args)

  # Rack::ETag adds the ETag and answers 304, so browsers revalidate cheaply.
  def cached
    key = [ "page", *site.content_version, request.base_url, params[:path].to_s ]
    if (page = Rails.cache.read(key))
      return render body: page.first, content_type: page.last
    end

    yield
    Rails.cache.write(key, [ response.body, response.media_type ], expires_in: CACHE_TTL) if response.status == 200
  end

  def show_error = render_not_found
  def show_redirect(location) = redirect_to(location, status: :moved_permanently, allow_other_host: true)

  def show_list
    section = @result.section
    articles = section.ordered_articles.includes(:user, :tags).limit(section.articles_per_page)
    render_theme(:section, section:, assigns: { "articles" => articles.map(&:to_liquid) })
  end

  def show_page(permalink = nil)
    section = @result.section
    article = permalink ? section.articles.published.find_by(permalink:) : section.ordered_articles.first
    return render_not_found unless article

    drop = article.to_liquid(mode: :single, page: permalink.nil?)
    render_theme(:page, section:, assigns: { "article" => drop, "articles" => [ drop ] })
  end

  def show_archives(year = nil, month = nil)
    section = @result.section
    now = Time.now.utc
    date = Time.utc(year || now.year, month || (year ? 1 : now.month))
    articles = section.articles.published.in_month(date.year, date.month).newest_first.includes(:user, :tags)
    render_theme(:archive, section:, assigns: { "articles" => articles.map(&:to_liquid), "archive_date" => date })
  end

  def show_tags(*names)
    articles = names.empty? ? [] : site.articles.published.tagged_with(names).newest_first.includes(:user, :tags).limit(site.articles_per_page)
    render_theme(:tag, assigns: { "articles" => articles.map(&:to_liquid), "tags" => names.map { |name| ERB::Util.html_escape(name).to_s } })
  end

  def show_search
    query = params[:q].to_s.first(200)
    section = site.sections.find_by(path: params[:s].to_s) if params[:s]
    scope = (section ? section.articles : site.articles).published
    scope = query.blank? ? scope.none : scope.search(query)
    page = Paginator.new(scope.newest_first.includes(:user, :tags), page: params[:page], per_page: site.articles_per_page)
    link = ->(number) { number ? ERB::Util.html_escape(site.search_url(query, number)).to_s : "" }
    render_theme(:search, section:, assigns: {
      "articles" => page.map(&:to_liquid), "search_string" => ERB::Util.html_escape(query).to_s, "search_count" => page.total,
      "previous_page" => link[page.previous_page], "next_page" => link[page.next_page]
    })
  end

  def show_single(params) = with_article(params) { |article| render_article(article) }

  # Where a visitor lands after commenting.
  def show_comment(params, _id)
    with_article(params) { |article| render_article(article, message: renderer.message("thanks_for_comment", "Thanks for the comment!")) }
  end

  def show_comments(params)
    with_article(params) { |article| redirect_to "#{site.article_path(article)}#comments" }
  end

  def show_comments_feed(params)
    with_article(params) do |article|
      @comments = article.comments.approved.newest_first.includes(:article).limit(50)
      render "feeds/show", formats: :xml, locals: { title: "Comments on #{article.title}" }
    end
  end

  def show_changes_feed(params)
    with_article(params) do |article|
      @versions = article.versions.public_history.includes(:updater)
      @article = article
      render "feeds/changes", formats: :xml
    end
  end

  def with_article(params)
    article = site.find_article(**params)
    article ? yield(article) : render_not_found
  end
end
