# Every address worth indexing, as [path, last change]. A page that belongs to a
# paged section is listed under that section, matching Site#canonical_path.
class Sitemap
  LIMIT = 50_000 # the most the sitemap format allows in one file

  def initialize(site)
    @site = site
  end

  def entries = (section_entries + article_entries).first(LIMIT)

  private

  def section_entries
    @site.sections.map do |section|
      article = section.paged? ? section.ordered_articles.first : nil
      [ section.url_path, article&.updated_at || section.articles.published.maximum(:updated_at) ]
    end
  end

  def article_entries
    permalink = Permalink.new(@site.permalink_style)
    @site.articles.published.newest_first.limit(LIMIT).select(:id, :permalink, :published_at, :updated_at).filter_map do |article|
      path = page_paths.fetch(article.id) { permalink.build(article) }
      [ path, article.updated_at ] if path
    end
  end

  # nil for the first page of a section, which the section's own entry covers.
  def page_paths
    @page_paths ||= @site.sections.select(&:paged?).sort_by { |section| [ section.name, section.id ] }.reverse.each_with_object({}) do |section, paths|
      section.ordered_articles.pluck(:id, :permalink).each_with_index do |(id, slug), index|
        paths[id] = index.zero? ? nil : section.url_path(slug)
      end
    end
  end
end
