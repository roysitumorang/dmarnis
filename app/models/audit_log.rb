# One change to one row, written by a database trigger. See db/migrate/*_add_audit_trail.rb.
class AuditLog < ApplicationRecord
  KEPT_FOR = 1.year

  scope :oldest_first, -> { order(:created_at, :id) }

  def self.purge_expired = where(created_at: ...KEPT_FOR.ago).in_batches(of: 5_000).delete_all
  def readonly? = true
end
