# Asks Akismet about a new comment, so the visitor doesn't have to wait for it.
# While Akismet can't be reached the comment stays hidden for a moderator.
class ScreenCommentJob < ApplicationJob
  retry_on Akismet::Error, wait: :polynomially_longer, attempts: 6 do |job, error|
    Rails.logger.warn("Akismet never answered about comment #{job.arguments.first.id}: #{error.message}")
  end

  def perform(comment)
    comment.approve! if comment.untouched? && !Akismet.new(comment.site).spam?(comment)
  end
end
