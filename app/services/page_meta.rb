# The tags search engines and link previews read. They are added to every theme's
# <head>; anything the theme already writes itself is left alone.
class PageMeta
  DESCRIPTION_LENGTH = 160
  HIDDEN = %i[error search].freeze

  def initialize(site, base_url:, path:, type:, section: nil, article: nil, noindex: false)
    @site = site
    @base_url = base_url
    @path = path
    @type = type
    @section = section
    @article = article
    @noindex = noindex || HIDDEN.include?(type)
  end

  def insert_into(html)
    opening, closing = html.index(/<head[\s>]/i), html.index("</head>")
    return html unless opening && closing && opening < closing

    head = html[opening...closing]
    additions = tags.reject { |pattern, _| head.match?(pattern) }.map(&:last)
    html.dup.insert(closing, "#{additions.join("\n")}\n")
  end

  private

  def tags
    return [ meta(:name, "robots", "noindex") ] if @noindex

    [
      [ /rel=["']?canonical/i, %(<link rel="canonical" href="#{escape(url)}">) ],
      meta(:name, "description", description),
      meta(:property, "og:title", title),
      meta(:property, "og:type", @article ? "article" : "website"),
      meta(:property, "og:url", url),
      meta(:property, "og:site_name", @site.title),
      meta(:property, "og:description", description),
      meta(:property, "og:image", image),
      (meta(:property, "article:published_time", @article.published_at&.utc&.iso8601) if @article),
      meta(:name, "twitter:card", image ? "summary_large_image" : "summary")
    ].compact
  end

  def meta(attribute, name, value)
    return if value.blank?

    [ /#{attribute}=["']?#{Regexp.escape(name)}["'\s>]/i, %(<meta #{attribute}="#{name}" content="#{escape(value)}">) ]
  end

  def url = @url ||= "#{@base_url}#{@article ? @site.canonical_path(@article) : @path}"
  def title = @article&.title || (@section.name if @section && !@section.home?) || @site.title

  def description
    @description ||=
      if @article
        @article.meta_description.presence || plain(@article.excerpt_html).presence || plain(@article.body_html)
      elsif @section.nil? || @section.home?
        @site.subtitle.to_s
      else
        ""
      end
  end

  def plain(html)
    text = Nokogiri::HTML5.fragment(html.to_s).xpath(".//text()[not(ancestor::pre or ancestor::script or ancestor::style)]").map(&:text).join(" ")
    text.squish.truncate(DESCRIPTION_LENGTH, separator: " ", omission: "…")
  end

  # The first attached picture, or else the first one shown in the article.
  def image
    return @image if defined?(@image)

    @image = @article && absolute(attached_image || body_image)
  end

  def attached_image
    asset = @article.assets.with_attached_file.find { |candidate| candidate.image? && candidate.content_type != "image/svg+xml" }
    Rails.application.routes.url_helpers.rails_storage_proxy_path(asset.file, only_path: true) if asset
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

  def escape(value) = ERB::Util.html_escape(value.to_s)
end
