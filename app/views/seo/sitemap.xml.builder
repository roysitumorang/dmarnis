xml.instruct!
xml.urlset xmlns: "http://www.sitemaps.org/schemas/sitemap/0.9" do
  @entries.each do |path, changed_at|
    xml.url do
      xml.loc "#{canonical_base_url}#{path}"
      xml.lastmod changed_at.utc.iso8601 if changed_at
    end
  end
end
