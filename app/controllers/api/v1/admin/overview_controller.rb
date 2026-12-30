class Api::V1::Admin::OverviewController < Api::V1::Admin::BaseController
  MOST_READ_DAYS = 7

  def show
    render json: {
      events: site.events.newest_first.includes(:user).limit(50).map { |event| present.event(event) },
      waiting_comments: site.comments.unapproved.count,
      drafts: site.articles.drafts.order(updated_at: :desc).limit(5).map { |article| article.slice(:id, :title) },
      most_read: most_read,
      users: site.users.enabled.order(:login).pluck(:login)
    }
  end

  private

  def most_read
    top = ArticleView.since(Time.zone.today - (MOST_READ_DAYS - 1)).where(article_id: site.articles.select(:id)).group(:article_id)
                     .order(Arel.sql("sum(views) DESC, article_id")).limit(5).sum(:views)
    titles = site.articles.where(id: top.keys).pluck(:id, :title).to_h
    top.map { |id, views| { id:, title: titles[id], views: } }
  end
end
