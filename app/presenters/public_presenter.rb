# The JSON visitors' pages are drawn from. Times are UTC; the client shows them
# in the site's time zone.
class PublicPresenter
  MONTHS = 12

  def initialize(site)
    @site = site
  end

  def site(current = nil)
    home = @site.home_section
    {
      title: @site.title, subtitle: @site.subtitle, lang: @site.lang, timezone: @site.timezone, search_url: "/#{@site.search_path}",
      sections: @site.sections.partition(&:home?).flatten.map { |section| section(section, current:) },
      tags: @site.tags.map { |tag| tag(tag.name) },
      months: home ? months(home) : []
    }
  end

  def section(section, current: nil)
    { name: section.name, url: section.url_path, home: section.home?, paged: section.paged?, current: section == current,
      feed_url: [ "/feed", section.path.presence, "atom.xml" ].compact.join("/") }
  end

  def tag(name) = { name:, url: @site.tag_url(name) }

  # In lists: the excerpt when there is one, otherwise the whole text.
  def summary(article)
    base(article).merge(content_html: article.excerpt_html.presence || article.body_html.to_s, has_more: article.excerpt_html.present?)
  end

  def full(article)
    base(article).merge(
      content_html: article.body_html.presence || article.excerpt_html.to_s,
      accepts_comments: article.accept_comments?,
      comments: article.comments.approved.oldest_first.map { |comment| comment(comment, article) }
    )
  end

  def comment(comment, article)
    { id: comment.id, author: comment.author, author_url: comment.author_url, body_html: comment.body_html, created_at: comment.created_at&.utc,
      by: comment.user_id.nil? ? "guest" : (comment.user_id == article.user_id ? "author" : "user") }
  end

  private

  def base(article)
    { id: article.id, title: article.title, url: @site.article_path(article), author: article.user.login,
      published_at: article.published_at&.utc, updated_at: article.updated_at.utc,
      comments_count: article.comments_count, tags: article.tags.map { |tag| tag(tag.name) } }
  end

  # The latest months that have articles, as archive links.
  def months(section)
    month = Arel.sql("date_trunc('month', articles.published_at)")
    section.articles.published.group(month).order(month.desc).limit(MONTHS).pluck(month).map do |date|
      { year: date.year, month: date.month, url: "#{section.url_path(section.archive_path)}/#{date.year}/#{date.month}" }
    end
  end
end
