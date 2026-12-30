class ArticleVersion < ApplicationRecord
  belongs_to :article
  belongs_to :updater, class_name: "User", optional: true

  # Revisions saved while the article was a draft are never shown in public feeds.
  scope :public_history, -> { where(published_at: ..Time.current) }

  def body_html = TextFilter.render(body, filter)
  def excerpt_html = TextFilter.render(excerpt, filter)
end
