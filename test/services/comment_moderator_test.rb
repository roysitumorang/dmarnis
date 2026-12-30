require "test_helper"

class CommentModeratorTest < ActiveSupport::TestCase
  setup do
    @site = create_site(akismet_key: "key", akismet_url: "https://www.example.com", approve_comments: true)
    @comment = create_article(@site, create_user("ann", site: @site)).comments.new(author: "V", body: "x", author_ip: "127.0.0.1")
  end

  test "follows Akismet, and holds the comment when Akismet fails" do
    { ->(_) { false } => true, ->(_) { true } => false, ->(_) { raise Akismet::Error, "down" } => false }.each do |answer, approved|
      akismet = Object.new
      akismet.define_singleton_method(:spam?, &answer)
      with_akismet(akismet) { CommentModerator.new(@site).screen(@comment) }
      assert_equal approved, @comment.approved
    end
  end

  test "uses the site's setting without Akismet" do
    @site.update!(akismet_key: nil)
    CommentModerator.new(@site).screen(@comment)
    assert @comment.approved
  end

  private

  def with_akismet(fake)
    original = Akismet.method(:new)
    Akismet.define_singleton_method(:new) { |*| fake }
    yield
  ensure
    Akismet.define_singleton_method(:new, original)
  end
end
