# Site activity for feed readers, which can only log in with HTTP Basic.
class OverviewController < XmlController
  rate_limit to: 30, within: 3.minutes

  def show
    user = authenticate_with_http_basic { |login, password| User.authenticate_for(site, login, password) }
    return request_http_basic_authentication("Site activity") unless user

    @events = site.events.newest_first.includes(:article, :user).limit(25)
    render formats: :xml
  end
end
