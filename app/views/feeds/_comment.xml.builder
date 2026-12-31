xml.entry do
  xml.title "#{comment.author} on #{strip_tags(comment.article.title)}"
  xml.id feed_id(comment, comment.created_at)
  xml.author { xml.name comment.author }
  xml.published comment.created_at.xmlschema
  xml.updated comment.updated_at.xmlschema
  xml.link rel: "alternate", type: "text/html", href: "#{canonical_base_url}#{site.article_path(comment.article)}#comment-#{comment.id}"
  xml.content comment.body_html, type: "html"
end
