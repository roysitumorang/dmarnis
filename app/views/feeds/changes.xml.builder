xml.instruct!
xml.feed xmlns: "http://www.w3.org/2005/Atom", "xml:lang": site.lang do
  link = "#{canonical_base_url}#{site.article_path(@article)}"
  xml.title "#{site.title}: Changes to #{@article.title}"
  xml.id "#{feed_id(@article, @article.created_at)}/changes"
  xml.link rel: "self", type: "application/atom+xml", href: "#{canonical_base_url}#{request.fullpath}"
  xml.link rel: "alternate", type: "text/html", href: link
  xml.updated @article.updated_at.xmlschema
  @versions.each do |version|
    xml.entry do
      xml.title "#{strip_tags(version.title)} (revision #{version.version})"
      xml.id "#{feed_id(@article, @article.created_at)}/#{version.version}"
      xml.author { xml.name version.updater&.login || @article.user.login }
      xml.updated version.created_at.xmlschema
      xml.link rel: "alternate", type: "text/html", href: link
      xml.content absolute_html([ version.excerpt_html, version.body_html ].compact_blank.join("\n")), type: "html"
    end
  end
end
