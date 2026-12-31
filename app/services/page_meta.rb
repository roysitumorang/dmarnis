# What search engines and link previews should be told about a page.
class PageMeta
  DESCRIPTION_LENGTH = 160
  HIDDEN = %i[error search].freeze

  def initialize(site, base_url:, path:, type:, section: nil, article: nil)
    @site = site
    @base_url = base_url
    @path = path
    @type = type
    @section = section
    @article = article
  end

  def to_h
    return { title:, noindex: true } if HIDDEN.include?(@type)

    { title:, description: description.presence, canonical_url: "#{@base_url}#{@article ? @site.canonical_path(@article) : @path}",
      type: @article ? "article" : "website", image_url: image, published_at: @article&.published_at&.utc, noindex: false }
  end

  private

  def title = @article&.title || (@section.name if @section && !@section.home?) || @site.title

  def description
    if @article
      @article.meta_description.presence || plain(@article.excerpt_html).presence || plain(@article.body_html)
    elsif @section.nil? || @section.home?
      @site.subtitle.to_s
    end
  end

  def plain(html)
    text = Nokogiri::HTML5.fragment(html.to_s).xpath(".//text()[not(ancestor::pre or ancestor::script or ancestor::style)]").map(&:text).join(" ")
    text.squish.truncate(DESCRIPTION_LENGTH, separator: " ", omission: "…")
  end

  # The first attached picture, or else the first one shown in the article.
  def image = @article && absolute(attached_image || body_image)

  def attached_image
    @article.assets.with_attached_file.find { |asset| asset.image? && asset.content_type != "image/svg+xml" }&.url
  end

  def body_image
    CGI.unescapeHTML(@article.body_html.to_s[/<img\s[^>]*?src=["']([^"']+)["']/i, 1].to_s)
  end

  def absolute(source)
    case source
    when %r{\Ahttps?://}i then source
    when %r{\A/(?!/)} then "#{@base_url}#{source}"
    end
  end
end
