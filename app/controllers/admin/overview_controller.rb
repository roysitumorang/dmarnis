class Admin::OverviewController < Admin::BaseController
  skip_before_action :require_login, only: :feed
  rate_limit to: 30, within: 3.minutes, only: :feed

  def index
    Article.purge_trash(site)
    Autosave.purge_expired
    today = Time.zone.today
    @events = site.events.newest_first.includes(:article, :user, :comment).limit(50).group_by do |event|
      case event.created_at.to_date
      when today then "Today"
      when today.yesterday then "Yesterday"
      else "Earlier"
      end
    end
    @waiting = site.comments.unapproved.count
    @drafts = site.articles.drafts.order(updated_at: :desc).limit(5)
    @users = site.users.enabled.order(:login)
  end

  # Feed readers can't fill in a login form, so this one uses HTTP Basic.
  def feed
    user = authenticate_with_http_basic { |login, password| User.authenticate_for(site, login, password) }
    return request_http_basic_authentication("Site activity") unless user

    @events = site.events.newest_first.includes(:article, :user).limit(25)
    render formats: :xml
  end
end
