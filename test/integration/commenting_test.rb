require "test_helper"

class CommentingTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    @ann = create_user("ann", site: @site)
    @article = create_article(@site, @ann)
    @path = @site.article_path(@article)
    @fields = { author: "Vic", author_email: "vic@example.com", body: "Hi <script>x</script>" }
  end

  test "a comment waits for approval" do
    assert_difference(-> { @article.comments.unapproved.count }) { comment }
    assert_response :see_other
    follow_redirect!
    assert_select "#comment-message"
    assert_no_match "Vic", response.body
  end

  test "a comment is public at once when the site allows it" do
    @site.update!(approve_comments: true)
    comment
    get @path
    assert_select "#comments strong", "Vic"
    assert_no_match "<script>x", response.body
  end

  test "mistakes keep what was typed, escaped" do
    assert_no_difference(-> { Comment.count }) { comment(author: "", author_email: %("><b>), body: "kept") }
    assert_select "#comment-errors li", minimum: 1
    assert_select "textarea", "kept"
    assert_no_match "<b>", response.body
  end

  test "preview doesn't save" do
    assert_no_difference(-> { Comment.count }) { comment(preview: "1") }
    assert_select ".comment", /preview/
  end

  test "closed articles refuse comments" do
    @article.update!(comment_age: -1)
    assert_no_difference(-> { Comment.count }) { comment }
    assert_response :success
  end

  test "visitors can't approve themselves or set internal fields" do
    comment(approved: "1", user_id: @ann.id, site_id: 99)
    saved = Comment.last
    assert_equal [ false, nil, @site.id ], [ saved.approved, saved.user_id, saved.site_id ]
  end

  test "an author is credited only when the post comes from this site" do
    log_in @ann
    comment
    assert_nil Comment.last.user
    post "#{@path}/comments", params: { comment: @fields }, headers: { "Origin" => "http://www.example.com" }
    assert_equal @ann, Comment.last.user
  end

  test "posting anywhere else is 404" do
    post "/nope", params: { comment: @fields }
    assert_response :not_found
    post "/2001/1/1/nope/comments", params: { comment: @fields }
    assert_response :not_found
  end

  private

  def comment(**overrides) = post("#{@path}/comments", params: { comment: @fields.merge(overrides) })
end
