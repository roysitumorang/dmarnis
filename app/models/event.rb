class Event < ApplicationRecord
  belongs_to :site
  belongs_to :article
  belongs_to :user, optional: true
  belongs_to :comment, optional: true
  validates :mode, inclusion: { in: %w[publish edit comment] }
  validates :title, presence: true
  # Not about anything in the trash.
  scope :visible, -> { where(article_id: Article.kept.select(:id)).where("events.comment_id IS NULL OR events.comment_id IN (?)", Comment.kept.select(:id)) }
  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  def actor = author.presence || user&.login || "Someone"
end
