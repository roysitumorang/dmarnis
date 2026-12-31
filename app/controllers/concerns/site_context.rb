# Finds the site by host name and works in its time zone.
module SiteContext
  extend ActiveSupport::Concern

  included do
    before_action :set_site
    around_action :use_site_time_zone
    helper_method :site, :canonical_base_url if respond_to?(:helper_method)
  end

  private

  def site = Current.site

  def set_site
    Current.site = Site.for_host(request.host)
    render json: { error: "No site has been set up yet. Run: bin/rails dmarnis:setup" }, status: :service_unavailable unless site
  end

  def use_site_time_zone(&) = Time.use_zone(site.timezone, &)

  # Unknown host names show the first site, so links that leave the page always
  # name the site's own host.
  def canonical_base_url
    request.host == site.host ? request.base_url : "#{request.protocol}#{site.host}"
  end
end
