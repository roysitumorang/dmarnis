require "test_helper"

class CommentsTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    @ann = create_user("ann", site: @site)
    @article = create_article(@site, @ann)
  end

  test "a comment waits for approval unless the site publishes at once" do
    comment
    assert_response :created
    assert_equal false, json["approved"]
    @site.update!(approve_comments: true)
    comment
    api_get "/page", { path: URI(json["url"]).path }
    assert_equal "comment_received", json["notice"]
    assert_equal [ "Vic" ], json["article"]["comments"].pluck("author")
    assert_no_match "<script", json["article"]["comments"].first["body_html"]
  end

  test "mistakes, previews and closed articles save nothing" do
    assert_no_difference(-> { Comment.count }) do
      comment({ author: "" })
      assert_response :unprocessable_content
      assert_equal [ "author" ], json["fields"].keys
      comment({}, preview: true)
      assert_equal [ "Vic", "guest" ], json["comment"].values_at("author", "by")
      @article.update!(comment_age: -1)
      comment
      assert_response :forbidden
      @article.trash!
      comment
      assert_response :not_found
    end
  end

  test "visitors can't approve themselves or set internal fields" do
    comment({ approved: true, user_id: @ann.id, site_id: SecureRandom.uuid })
    saved = Comment.last
    assert_equal [ false, nil, @site.id ], [ saved.approved, saved.user_id, saved.site_id ]
  end

  test "an author is credited only when the client vouches for the request" do
    log_in @ann
    comment
    assert_equal @ann, Comment.newest_first.first.user
    post "/api/v1/comments", params: { article_id: @article.id, comment: { author: "Vic", body: "Hi" } }
    assert_nil Comment.newest_first.first.user
  end

  test "private details stay private" do
    create_comment(@article, author_email: "hidden@example.com", author_ip: "203.0.113.9")
    api_get "/page", { path: @site.article_path(@article) }
    assert_no_match(/hidden@example.com|203\.0\.113\.9|ann@example.com/, response.body)
  end

  private

  def comment(fields = {}, **options)
    api_post "/comments", { article_id: @article.id, comment: { author: "Vic", body: "Hi <script>x</script>" }.merge(fields), **options }
  end
end
