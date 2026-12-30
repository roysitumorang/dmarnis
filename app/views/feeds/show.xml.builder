xml.instruct!
xml.feed xmlns: "http://www.w3.org/2005/Atom", "xml:lang": site.lang do
  entries = (@articles || @comments).to_a
  xml.title [ site.title, title ].compact_blank.join(": ")
  xml.subtitle site.subtitle if site.subtitle.present?
  xml.id "tag:#{site.host},2026:#{request.path}"
  xml.link rel: "self", type: "application/atom+xml", href: "#{canonical_base_url}#{request.fullpath}"
  xml.link rel: "alternate", type: "text/html", href: "#{canonical_base_url}/"
  xml.updated (entries.filter_map(&:updated_at).max || site.updated_at).xmlschema
  if @articles
    entries.each { |article| xml << render("feeds/article", article:) }
  else
    entries.each { |comment| xml << render("feeds/comment", comment:) }
  end
end
