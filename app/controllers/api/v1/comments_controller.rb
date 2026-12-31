# Visitors aren't logged in, so the client header is optional here. It only
# decides whether a logged-in author is credited.
class Api::V1::CommentsController < ApplicationController
  skip_before_action :require_client_header
  rate_limit to: 5, within: 1.minute, with: -> { render_error "Too many comments. Wait a minute and try again.", :too_many_requests }

  def create
    article = site.articles.published.find(params[:article_id].to_s)
    return render_error("Comments are closed for this article.", :forbidden) unless article.accept_comments?

    comment = article.comments.new(params.expect(comment: %i[author author_email author_url body]))
    comment.assign_attributes(author_ip: request.remote_ip, user_agent: request.user_agent.to_s.first(255),
                              referrer: params[:referrer].to_s.first(255), user: (current_user if from_client? && resume_session))
    return render_invalid(comment) if comment.invalid?

    if params[:preview].present?
      comment.body_html = TextFilter.render_untrusted(comment.body, comment.filter)
      return render(json: { comment: PublicPresenter.new(site).comment(comment, article) })
    end

    Audit.as(comment.user) { CommentModerator.new(site).accept(comment) }
    render json: { id: comment.id, approved: comment.approved, url: "#{site.article_path(article)}/comments/#{comment.id}#comment-#{comment.id}" }, status: :created
  end
end
