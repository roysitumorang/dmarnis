class SiteDrop < BaseDrop
  exposes :host, :title, :subtitle, :lang, :email, :articles_per_page, :tag_path, :search_path

  def initialize(record, section = nil)
    super(record)
    @current_section = section
  end

  def accept_comments = record.accept_comments?
  def sections = @sections ||= record.sections.partition(&:home?).flatten.map { |s| s.to_liquid(current: s == @current_section) }
  def current_section = sections.find(&:current)
  def home_section = sections.find(&:is_home)
  def blog_sections = sections.select(&:is_blog)
  def page_sections = sections.select(&:is_paged)
  def tags = @tags ||= record.tags.map(&:name)
  def latest_articles = articles_limited(nil)
  def latest_comments = comments_limited(nil)

  protected

  def articles_limited(limit)
    record.articles.published.newest_first.includes(:user, :tags).limit(limit || record.articles_per_page).map(&:to_liquid)
  end

  def comments_limited(limit)
    record.comments.approved.newest_first.includes(:article).limit(limit || record.articles_per_page).map(&:to_liquid)
  end
end
