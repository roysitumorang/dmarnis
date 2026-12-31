# Pages are cached per site and path; saving any content touches the site, which
# moves all its pages to new cache keys. Rack::ETag answers 304.
class Api::V1::PagesController < ApplicationController
  # Age-based changes (comments closing) appear within this time.
  CACHE_TTL = 5.minutes
  CACHED = %i[list page single archives tags].freeze

  def show
    path = params[:path].to_s.delete_prefix("/")
    result = Dispatcher.call(site, path)
    key = [ "page", *site.content_version, canonical_base_url, path ] if CACHED.include?(result.action)
    json = key && Rails.cache.read(key)
    return render(json:) if json

    page = PublicPage.new(site, result, path:, base_url: canonical_base_url, params: params.permit(:q, :page)).to_h
    return render(json: page, status: :not_found) if page[:type] == :error

    json = page.to_json
    Rails.cache.write(key, json, expires_in: CACHE_TTL) if key
    render json:
  end
end
