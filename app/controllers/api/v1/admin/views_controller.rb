class Api::V1::Admin::ViewsController < Api::V1::Admin::BaseController
  DAYS = 30

  # One article's views: every day of the last month, and the total.
  def show
    article = site.articles.find(params[:article_id])
    today = Time.zone.today
    first = today - (DAYS - 1)
    counted = article.views.since(first).pluck(:viewed_on, :views).to_h
    render json: { title: article.title, total: article.views.sum(:views), days: (first..today).map { |date| { date:, views: counted.fetch(date, 0) } } }
  end
end
