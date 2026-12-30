xml.instruct!
xml.feed xmlns: "http://www.w3.org/2005/Atom" do
  xml.title "#{site.title}: activity"
  xml.id "tag:#{site.host},2026:activity"
  xml.link rel: "self", type: "application/atom+xml", href: "#{canonical_base_url}#{request.fullpath}"
  xml.updated (@events.first&.created_at || site.updated_at).xmlschema
  @events.each do |event|
    xml.entry do
      xml.title event_summary(event)
      xml.id "tag:#{site.host},#{event.created_at.utc.to_date.iso8601}:event/#{event.id}"
      xml.author { xml.name event.actor }
      xml.updated event.created_at.xmlschema
      xml.link rel: "alternate", type: "text/html", href: "#{canonical_base_url}/admin/articles/#{event.article_id}"
      xml.content truncate(strip_tags(event.body.to_s), length: 500), type: "text"
    end
  end
end
