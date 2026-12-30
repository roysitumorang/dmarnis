class Api::V1::Admin::OverviewController < Api::V1::Admin::BaseController
  def show
    Article.purge_trash(site)
    Autosave.purge_expired
    render json: {
      events: site.events.newest_first.includes(:user).limit(50).map { |event| present.event(event) },
      waiting_comments: site.comments.unapproved.count,
      drafts: site.articles.drafts.order(updated_at: :desc).limit(5).map { |article| article.slice(:id, :title) },
      users: site.users.enabled.order(:login).pluck(:login)
    }
  end
end
