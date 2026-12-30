# Public pages are cached and themes write their own forms, so comment posts
# carry no CSRF token. Nothing here trusts the visitor's login, and posts are
# rate limited and moderated instead.
class CommentsController < ApplicationController
  include PublicPages

  skip_forgery_protection
  rate_limit to: 5, within: 1.minute, with: -> { render plain: "Too many comments. Wait a minute and try again.", status: :too_many_requests }

  def create
    result = Dispatcher.call(site, params[:path])
    return render_not_found unless result.action == :comments
    return render_not_found unless (article = site.find_article(**result.args.first))

    fields = params.fetch(:comment, {}).permit(:author, :author_email, :author_url, :body, :preview)
    preview = fields.delete(:preview).present?
    submitted = fields.to_h.transform_values { |value| value.to_s }
    comment = article.comments.new(fields.merge(author_ip: request.remote_ip, user_agent: request.user_agent.to_s.first(255),
                                                referrer: request.referer.to_s.first(255), user: same_origin_user))

    if !article.accept_comments?
      render_article(article, errors: [ renderer.message("commenting_disabled", "Comments are closed for this article.") ])
    elsif comment.invalid?
      render_article(article, errors: comment.errors.full_messages.map { |message| ERB::Util.html_escape(message).to_s }, submitted:)
    elsif preview
      render_article(article, preview: comment, errors: [ renderer.message("previewing_comment", "This is a preview. Your comment isn't posted yet.") ], submitted:)
    else
      CommentModerator.new(site).screen(comment)
      comment.save!
      redirect_to "#{site.article_path(article)}/comments/#{comment.id}#comment-#{comment.id}", status: :see_other
    end
  end

  private

  # Another website could submit this form from a logged-in author's browser, so
  # the comment is only credited to them when the browser says it came from here.
  def same_origin_user
    resume_session && Current.user if request.origin == request.base_url
  end
end
