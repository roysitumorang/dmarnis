# Tells Akismet when a moderator disagreed with it.
class TeachAkismetJob < ApplicationJob
  retry_on Akismet::Error, wait: :polynomially_longer, attempts: 6 do |_job, error|
    Rails.logger.warn("Akismet couldn't be taught: #{error.message}")
  end

  def perform(comment, verdict)
    Akismet.new(comment.site).public_send(verdict == "spam" ? :submit_spam : :submit_ham, comment) if comment.site.akismet?
  end
end
