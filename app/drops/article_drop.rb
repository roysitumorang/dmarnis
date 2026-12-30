class ArticleDrop < BaseDrop
  exposes :title, :permalink, :comments_count
  exposes_times :published_at, :updated_at

  def initialize(record, mode: :list, page: false, preview: nil)
    super(record)
    @mode = mode
    @page = page
    @preview = preview
  end

  def body = record.body_html
  def excerpt = record.excerpt_html.presence
  def accept_comments = record.accept_comments?
  def is_page_home = @page
  def author = record.user

  # The full text on an article's own page, otherwise the excerpt when there is one.
  def content = (@mode == :single ? [ body, excerpt ] : [ excerpt, body ]).find(&:present?).to_s

  def url = @url ||= site.article_path(record)
  def comments_feed_url = "#{url}/comments.xml"
  def changes_feed_url = "#{url}/changes.xml"
  def comments = @comments ||= record.comments.approved.oldest_first.to_a + [ @preview ].compact
  def sections = @sections ||= record.sections.reject(&:home?).map(&:to_liquid)
  def blog_sections = sections.select(&:is_blog)
  def page_sections = sections.select(&:is_paged)
  def tags = @tags ||= record.tags.map(&:name)
  def assets = @assets ||= record.assets.with_attached_file.map(&:to_liquid)
end
