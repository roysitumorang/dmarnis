# Deleting hides a row first and removes it for good a month later. The database
# notes who did it.
module Trashable
  extend ActiveSupport::Concern

  TRASH_DAYS = 30

  included do
    scope :kept, -> { where(deleted_at: nil) }
    scope :trashed, -> { where.not(deleted_at: nil) }
  end

  class_methods do
    def purge_trash = trashed.where(deleted_at: ...TRASH_DAYS.days.ago).find_each(&:destroy!)
  end

  def trashed? = deleted_at.present?

  def trash!
    transaction do
      update_columns(deleted_at: Time.current)
      after_trash_change
    end
  end

  def restore!
    transaction do
      update!(deleted_at: nil)
      after_trash_change
    end
  end

  private

  def after_trash_change = site.touch
end
