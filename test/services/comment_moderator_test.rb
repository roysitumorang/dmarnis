require "test_helper"

class CommentModeratorTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @site = create_site(akismet_key: "key", akismet_url: "https://www.example.com", approve_comments: true)
    @article = create_article(@site, create_user("ann", site: @site))
    @moderator = CommentModerator.new(@site)
  end

  test "a comment is hidden until Akismet answers" do
    { false => true, true => false }.each do |spam, approved|
      comment = accept
      assert_not comment.approved
      with_akismet(->(_) { spam }) { perform_enqueued_jobs }
      assert_equal approved, comment.reload.approved
    end
  end

  test "it stays hidden and is asked about again while Akismet fails, then waits for a moderator" do
    comment = accept
    asked = 0
    with_akismet(->(_) { asked += 1; raise Akismet::Error, "down" }) { perform_enqueued_jobs { ScreenCommentJob.perform_later(comment) } }
    assert_equal 6, asked
    assert_not comment.reload.approved
  end

  test "a late answer never overrules a moderator" do
    comment = accept
    travel 1.minute
    @moderator.approve(comment)
    @moderator.unapprove(comment)
    with_akismet(->(_) { false }) { ScreenCommentJob.perform_now(comment.reload) }
    assert_not comment.reload.approved
  end

  test "a comment deleted meanwhile is forgotten" do
    accept.destroy!
    with_akismet(->(_) { flunk }) { assert_nothing_raised { perform_enqueued_jobs } }
  end

  test "Akismet learns from moderators" do
    comment = accept
    assert_enqueued_with(job: TeachAkismetJob, args: [ comment, "ham" ]) { @moderator.approve(comment) }
    assert_enqueued_with(job: TeachAkismetJob, args: [ comment, "spam" ]) { @moderator.unapprove(comment) }
  end

  test "without Akismet the site's setting decides at once" do
    @site.update!(akismet_key: nil)
    assert_no_enqueued_jobs(only: ScreenCommentJob) { assert accept.approved }
  end

  private

  def accept
    @article.comments.new(author: "V", body: "x", author_ip: "127.0.0.1").tap { |comment| @moderator.accept(comment) }
  end

  def with_akismet(answer)
    fake = Object.new
    fake.define_singleton_method(:spam?, &answer)
    fake.define_singleton_method(:submit_ham) { |_| }
    fake.define_singleton_method(:submit_spam) { |_| }
    original = Akismet.method(:new)
    Akismet.define_singleton_method(:new) { |*| fake }
    yield
  ensure
    Akismet.define_singleton_method(:new, original)
  end
end
