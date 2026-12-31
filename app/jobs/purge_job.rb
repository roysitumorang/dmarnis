# Runs every night; see config/recurring.yml.
class PurgeJob < ApplicationJob
  def perform
    # Sites come first: deleting one takes everything in it along.
    [ Site, Article, Comment, Section, Asset, Redirect ].each(&:purge_trash)
    Autosave.purge_expired
    Session.expired.delete_all
    AuditLog.purge_expired
  end
end
