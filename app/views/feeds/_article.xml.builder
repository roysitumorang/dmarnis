xml.entry do
  xml.title strip_tags(article.title)
  xml.id feed_id(article, article.created_at)
  xml.author { xml.name article.user.login }
  xml.published article.published_at.xmlschema
  xml.updated article.updated_at.xmlschema
  (article.sections.reject(&:home?).map(&:name) + article.tags.map(&:name)).uniq.each { |term| xml.category term: }
  xml.link rel: "alternate", type: "text/html", href: "#{canonical_base_url}#{site.article_path(article)}"
  if (podcast = article.podcast)
    xml.link rel: "enclosure", type: podcast.content_type, length: podcast.byte_size, href: "#{canonical_base_url}#{podcast.url}"
  end
  xml.summary absolute_html(article.excerpt_html), type: "html" if article.excerpt_html.present?
  xml.content absolute_html([ article.excerpt_html, article.body_html ].compact_blank.join("\n")), type: "html"
end
