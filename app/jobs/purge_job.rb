# Runs every night; see config/recurring.yml.
class PurgeJob < ApplicationJob
  def perform
    Article.purge_trash
    Autosave.purge_expired
    Session.expired.delete_all
  end
end
