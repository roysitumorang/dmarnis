class Event < ApplicationRecord
  belongs_to :site
  belongs_to :article
  belongs_to :user, optional: true
  belongs_to :comment, optional: true
  validates :mode, inclusion: { in: %w[publish edit comment] }
  validates :title, presence: true
  scope :on_kept_articles, -> { where(article_id: Article.kept.select(:id)) }
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  def actor = author.presence || user&.login || "Someone"
end
