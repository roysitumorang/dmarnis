# Decides whether a new comment is shown right away, and teaches Akismet when a
# moderator disagrees. If Akismet can't be reached, the comment waits for review.
class CommentModerator
  def initialize(site)
    @site = site
  end

  def screen(comment)
    comment.approved = @site.akismet? ? !Akismet.new(@site).spam?(comment) : @site.approve_comments?
  rescue Akismet::Error => e
    Rails.logger.warn("Akismet check failed: #{e.message}")
    comment.approved = false
  end

  def approve(comment)
    comment.approve!
    teach(:submit_ham, comment)
  end

  def unapprove(comment)
    comment.unapprove!
    teach(:submit_spam, comment)
  end

  private

  def teach(verdict, comment)
    Akismet.new(@site).public_send(verdict, comment) if @site.akismet?
  rescue Akismet::Error => e
    Rails.logger.warn("Akismet #{verdict} failed: #{e.message}")
  end
end
