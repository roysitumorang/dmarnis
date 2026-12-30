# Feeds and the sitemap are data formats with their own addresses, so they stay
# here and the client passes them through.
class XmlController < ActionController::Base
  include SiteContext

  private

  def not_found = head(:not_found)
end
