class SectionDrop < BaseDrop
  exposes :name, :path, :archive_path, :articles_per_page

  def initialize(record, current: false)
    super(record)
    @current = current
  end

  def current = @current
  def is_home = record.home?
  def is_blog = record.blog?
  def is_paged = record.paged?
  def url = "/#{record.path}"
  def articles_count = record.articles.published.count
  def articles = @articles ||= articles_limited(nil)
  def comments = @comments ||= comments_limited(nil)

  def pages
    @pages ||= record.ordered_articles.includes(:user, :tags).each_with_index.map { |article, index| article.to_liquid(page: index.zero?) }
  end

  # First days of the months since the oldest article, newest first.
  def months
    @months ||= begin
      oldest = record.articles.published.minimum(:published_at)&.utc&.to_date&.beginning_of_month
      list = []
      month = Time.now.utc.to_date.beginning_of_month
      while oldest && month >= oldest
        list << month
        month = month.prev_month
      end
      list
    end
  end

  def earliest_month = months.last

  protected

  def articles_limited(limit)
    record.ordered_articles.includes(:user, :tags).limit(limit || record.articles_per_page).map(&:to_liquid)
  end

  def comments_limited(limit)
    record.comments.includes(:article).limit(limit || record.articles_per_page).map(&:to_liquid)
  end
end
