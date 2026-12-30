# A copy of an article form someone hasn't saved yet. The browser picks the id,
# one per editing session, so two open tabs never overwrite each other.
class Autosave < ApplicationRecord
  FIELDS = %w[title permalink excerpt body meta_description filter published_at comment_age tag_list].freeze
  LIFETIME = 30.days
  MAX_BYTES = 2.megabytes

  belongs_to :site
  belongs_to :user
  belongs_to :article, optional: true

  validate { errors.add(:fields, "are too large") if fields.to_json.bytesize > MAX_BYTES }

  scope :newest_first, -> { order(updated_at: :desc) }

  def self.purge_expired = where(updated_at: ...LIFETIME.ago).delete_all

  def title = fields["title"].presence || "Untitled"
  def section_ids = Array(fields["section_ids"]).compact_blank
  def restore_to(article) = article.assign_attributes(fields.slice(*FIELDS))
end
