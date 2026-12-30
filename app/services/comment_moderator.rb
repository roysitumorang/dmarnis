# Decides whether a new comment is shown right away, and passes on to Akismet
# what a moderator decides later.
class CommentModerator
  def initialize(site)
    @site = site
  end

  # With Akismet, a comment is hidden until the answer comes back.
  def accept(comment)
    comment.approved = @site.approve_comments? && !@site.akismet?
    Comment.transaction do
      comment.save!
      ScreenCommentJob.perform_later(comment) if @site.akismet?
    end
  end

  def approve(comment)
    comment.approve!
    TeachAkismetJob.perform_later(comment, "ham") if @site.akismet?
  end

  def unapprove(comment)
    comment.unapprove!
    TeachAkismetJob.perform_later(comment, "spam") if @site.akismet?
  end
end
