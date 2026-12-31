# Page views, counted by dmarnis-client and sent every few seconds. The client
# never passes a visitor's own request on to this address.
class Api::V1::ViewsController < ApplicationController
  def create
    counts = params[:views].respond_to?(:to_unsafe_h) ? params[:views].to_unsafe_h : {}
    return render_error("Too many articles in one batch.", :content_too_large) if counts.size > ArticleView::BATCH_LIMIT

    ArticleView.add(counts)
    head :no_content
  end
end
