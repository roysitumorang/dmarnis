class SeoController < ApplicationController
  def sitemap
    return unless stale?(etag: [ site.content_version, canonical_base_url ])

    @entries = Sitemap.new(site).entries
    render formats: :xml
  end

  def robots
    render plain: <<~TEXT
      User-agent: *
      Disallow: /admin
      Disallow: /account
      Sitemap: #{canonical_base_url}/sitemap.xml
    TEXT
  end
end
