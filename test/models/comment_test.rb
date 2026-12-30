require "test_helper"

class CommentTest < ActiveSupport::TestCase
  setup do
    @site = create_site
    @article = create_article(@site, create_user("ann", site: @site))
  end

  test "only approved comments are counted, and approval logs one event" do
    comment = create_comment(@article, approved: false)
    assert_equal 0, @article.reload.comments_count
    comment.approve!
    comment.update!(body: "edited")
    assert_equal 1, @article.reload.comments_count
    assert_equal 1, Event.where(comment:).count
    comment.unapprove!
    assert_equal [ 0, 0 ], [ @article.reload.comments_count, Event.where(comment_id: comment.id).count ]
    comment.reload.approve!
    comment.destroy!
    assert_equal 0, @article.reload.comments_count
  end

  test "author links are http only" do
    { "example.com" => "https://example.com", "http://a.b/c" => "http://a.b/c", "javascript:alert(1)" => nil, "data:x" => nil, "" => nil, "ht tp://" => nil }.each do |given, kept|
      value = Comment.normalize_url(given)
      kept ? assert_equal(kept, value, given) : assert_nil(value, given)
    end
  end
end
