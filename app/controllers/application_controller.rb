class ApplicationController < ActionController::Base
  before_action :set_site
  around_action :use_site_time_zone

  helper_method :site

  private

  def site = Current.site

  def set_site
    Current.site = Site.for_host(request.host)
    render plain: "No site has been set up yet. Run: bin/rails dmarnis:setup", status: :service_unavailable unless site
  end

  def use_site_time_zone(&) = Time.use_zone(site.timezone, &)

  # Unknown host names show the first site, so links that leave the page always
  # name the site's own host.
  def canonical_base_url
    request.host == site.host ? request.base_url : "#{request.protocol}#{site.host}"
  end
  helper_method :canonical_base_url

  def not_found
    render file: Rails.public_path.join("404.html"), layout: false, status: :not_found
  end

  def sign_in(user)
    reset_session
    session_record = user.sessions.create!(ip_address: request.remote_ip, user_agent: request.user_agent.to_s.first(255))
    Current.session = session_record
    cookies.signed[:session_id] = { value: session_record.id, httponly: true, same_site: :lax, secure: request.ssl?,
                                    expires: (Session::LIFETIME.from_now if params[:remember_me] == "1") }
  end

  def resume_session
    Current.session ||= begin
      record = Session.active.includes(:user).find_by(id: cookies.signed[:session_id]) if cookies.signed[:session_id]
      record if record&.user&.enabled? && record.user.member_of?(site)
    end
  end

  def sign_out
    Current.session&.destroy
    Current.session = nil
    cookies.delete(:session_id)
    reset_session
  end
end
