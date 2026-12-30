require "test_helper"

# Runs jobs through the real queue tables, which the other tests replace.
class QueueTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  class NoteJob < ApplicationJob
    self.queue_adapter = :solid_queue
    cattr_accessor :notes, default: []
    limits_concurrency key: ->(text) { text }, to: 1

    def perform(text)
      raise "broken" if text == "bad"

      notes << text
    end
  end

  setup { NoteJob.notes.clear }

  test "jobs run in the order they were added" do
    texts = 10.times.map(&:to_s)
    ActiveJob.perform_all_later(texts.first(5).map { |text| NoteJob.new(text) })
    texts.last(5).each { |text| NoteJob.perform_later(text) }
    work
    assert_equal texts, NoteJob.notes
    assert_equal 10, SolidQueue::Job.finished.count
  end

  test "a job is dropped when the change around it is" do
    ActiveRecord::Base.transaction(requires_new: true) do
      NoteJob.perform_later("never")
      raise ActiveRecord::Rollback
    end
    assert_equal 0, SolidQueue::Job.count
  end

  test "scheduled jobs wait, and jobs with the same key take turns" do
    NoteJob.set(wait: 1.hour).perform_later("later")
    2.times { NoteJob.perform_later("same") }
    assert_equal [ 1, 1, 1 ], [ SolidQueue::ScheduledExecution, SolidQueue::ReadyExecution, SolidQueue::BlockedExecution ].map(&:count)
    2.times { work }
    assert_equal %w[same same], NoteJob.notes
    travel(61.minutes) { SolidQueue::ScheduledExecution.dispatch_next_batch(10) }
    work
    assert_equal "later", NoteJob.notes.last
  end

  test "failures are kept and can be tried again or thrown away" do
    NoteJob.perform_later("bad")
    work
    failure = SolidQueue::FailedExecution.sole
    assert_equal "broken", failure.message
    failure.retry
    assert_equal [ 0, 1 ], [ SolidQueue::FailedExecution.count, SolidQueue::ReadyExecution.count ]
    SolidQueue::Queue.find_by_name("default").clear
    assert_equal 0, SolidQueue::Job.count
  end

  test "mail is tried again when the mail server can't be reached" do
    ann = create_user("ann", site: create_site)
    tries = 0
    UserMailer.define_method(:password_reset) { |*| tries += 1; raise Errno::ECONNREFUSED }
    assert_equal MailJob, UserMailer.delivery_job
    begin
      perform_enqueued_jobs { UserMailer.password_reset(ann, ann.sites.first, "http://x").deliver_later }
    rescue Minitest::UnexpectedError, Errno::ECONNREFUSED # the last try gives up
    end
    assert_equal 5, tries
  ensure
    UserMailer.remove_method(:password_reset)
    load Rails.root.join("app/mailers/user_mailer.rb")
  end

  test "the nightly clean-up removes only what is old" do
    site = create_site
    ann = create_user("ann", site:)
    old, recent = 2.times.map { create_article(site, ann) }
    old.update_columns(deleted_at: 31.days.ago)
    recent.trash!
    2.times { |n| ann.sessions.create!(created_at: (n * 15).days.ago) }
    2.times { |n| site.autosaves.create!(user: ann, updated_at: (n * 31).days.ago) }
    PurgeJob.perform_now
    assert_equal [ [ recent ], 1, 1 ], [ Article.all.to_a, Session.count, Autosave.count ]
  end

  test "every scheduled task can be loaded" do
    tasks = SolidQueue::Configuration.new(recurring_schedule_file: "config/recurring.yml").configured_processes
    assert_not_empty tasks
    YAML.load_file(Rails.root.join("config/recurring.yml"), aliases: true)["production"].each do |key, options|
      assert SolidQueue::RecurringTask.from_configuration(key, **options.symbolize_keys).valid?, key
    end
  end

  private

  def work
    SolidQueue::ReadyExecution.claim("*", 100, nil).each do |execution|
      execution.perform
    rescue RuntimeError # already recorded as a failure
    end
  end
end
