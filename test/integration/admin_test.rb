require "test_helper"

class AdminTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    @ann = create_user("ann", site: @site)
    @boss = create_user("boss", site: @site, site_admin: true)
    @root = create_user("root", admin: true)
    @article = create_article(@site, @ann)
  end

  test "everything can be read by a global administrator" do
    log_in @root
    comment = create_comment(@article, approved: false)
    pages = @site.sections.create!(name: "Pages", paged: true)
    @article.sections << pages
    asset = upload("note.txt", "text/plain")
    [ "overview", "options", "articles", "articles?q=hello&filter=title", "articles?filter=tags&q=x", "articles?filter=draft", "articles?section=#{pages.id}",
      "articles/#{@article.id}", "articles/#{@article.id}/versions/1", "articles/#{@article.id}/preview", "autosaves", "trash", "comments",
      "comments?filter=unapproved", "comments?article_id=#{@article.id}", "comments/#{comment.id}", "sections", "sections/#{pages.id}", "assets",
      "assets?kind=other&q=note", "assets/#{asset.id}", "users", "users/#{@ann.id}", "sites", "sites/#{@site.id}", "settings", "redirects" ].each do |path|
      api_get "/admin/#{path}"
      assert_response :success, path
      assert_no_match(/password_digest/, response.body, path)
    end
  end

  test "members write but don't administer" do
    log_in @ann
    %W[articles comments assets overview options users/#{@ann.id}].each { |path| api_get "/admin/#{path}"; assert_response :success, path }
    %W[sections settings users sites redirects users/#{@boss.id}].each { |path| api_get "/admin/#{path}"; assert_response :forbidden, path }
    theirs = create_article(@site, @boss, title: "Not mine")
    api_delete "/admin/articles/#{theirs.id}"
    assert_response :forbidden
    assert_not theirs.reload.trashed?
    api_delete "/admin/articles/#{@article.id}"
    assert @article.reload.trashed?
  end

  test "site administrators can't touch global administrators or shared accounts" do
    log_in @boss
    api_patch "/admin/users/#{@root.id}", { user: { password: "hijacked!", password_confirmation: "hijacked!" } }
    assert_response :forbidden
    assert @root.reload.authenticate(TestData::PASSWORD)
    create_site(host: "other.example").memberships.create!(user: @ann)
    api_patch "/admin/users/#{@ann.id}", { user: { email: "x@example.com" } }
    assert_equal "ann@example.com", @ann.reload.email
    api_patch "/admin/users/#{@boss.id}", { user: { admin: true, login: "boss2" } }
    assert_equal [ "boss2", false ], @boss.reload.then { |user| [ user.login, user.admin ] }
    api_get "/admin/sites"
    assert_response :forbidden
  end

  test "malformed ids and another site's records are not found" do
    other = create_site(host: "other.example")
    foreign = create_article(other, @root, title: "Foreign")
    log_in @boss
    %W[articles/1 articles/#{foreign.id} sections/abc sections/#{other.home_section.id} trash/x].each do |path|
      path.start_with?("trash") ? api_patch("/admin/#{path}") : api_get("/admin/#{path}")
      assert_response :not_found, path
    end
    api_patch "/admin/articles/#{@article.id}", { article: { title: "Mine", section_ids: [ other.home_section.id ] } }
    assert_empty @article.reload.sections
  end

  test "writing, scheduling in site time, drafting and revising an article" do
    @site.update!(timezone: "Asia/Jakarta")
    log_in @ann
    api_post "/admin/articles", { article: { title: "New one", body: "x", filter: "markdown", comment_age: 7, tag_list: "a, b",
                                             published_at: "2030-01-01T07:00", section_ids: [ @site.home_section.id ] } }
    assert_response :created
    article = Article.find(json["id"])
    assert_equal [ "2030-01-01T07:00", "scheduled" ], json.values_at("published_at", "status")
    assert_equal [ Time.utc(2030, 1, 1), @ann, [ @site.home_section ], %w[a b] ],
                 [ article.published_at, article.user, article.sections.to_a, article.tags.map(&:name) ]

    api_patch "/admin/articles/#{article.id}", { draft: true, article: { body: "y", section_ids: [] } }
    assert_equal [ "draft", 2, [] ], json.values_at("status", "version", "section_ids")
    api_patch "/admin/articles/#{article.id}", { minor_edit: true, article: { body: "z" } }
    assert_equal [ "published", 2 ], json.values_at("status", "version")
    api_post "/admin/articles", { article: { title: "" } }
    assert_response :unprocessable_content
    assert_equal [ "title" ], json["fields"].keys
  end

  test "trash hides an article everywhere, and restoring brings it back" do
    @article.update!(title: "Findme", body: "remark", tag_list: "tea")
    path = @site.article_path(@article)
    create_comment(@article, body: "remark")
    log_in @ann
    api_delete "/admin/articles/#{@article.id}"
    [ "/", "/tags/tea", "/archives" ].each { |public_path| api_get "/page", { path: public_path }; assert_no_match(/Findme|remark/, response.body) }
    %w[/feed/atom.xml /feed/comments.xml /feed/all_comments.xml /sitemap.xml].each { |feed| get feed; assert_no_match(/Findme|remark|hello-world/, response.body, feed) }
    %w[overview articles comments].each { |name| api_get "/admin/#{name}"; assert_no_match(/Findme|remark/, response.body, name) }
    api_get "/admin/articles/#{@article.id}"
    assert_response :not_found

    log_in create_user("bob", site: @site)
    api_patch "/admin/trash/#{@article.id}"
    api_delete "/admin/trash/#{@article.id}"
    assert_response :forbidden
    log_in @ann
    api_patch "/admin/trash/#{@article.id}"
    api_get "/page", { path: }
    assert_equal "Findme", json["article"]["title"]
    @article.reload.trash!
    api_delete "/admin/trash/#{@article.id}"
    assert_not Article.exists?(@article.id)
  end

  test "trashed permalinks can be reused, and old trash is purged" do
    @article.trash!
    assert_equal "hello-world", create_article(@site, @ann).permalink
    @article.reload.restore!
    assert_equal "hello-world-2", @article.permalink
    @article.trash!
    travel(29.days) { Article.purge_trash }
    assert Article.exists?(@article.id)
    travel(31.days) { PurgeJob.perform_now }
    assert_not Article.exists?(@article.id)
  end

  test "unsaved copies are private, per tab, and cleared by saving" do
    log_in @ann
    id, other = SecureRandom.uuid_v7, SecureRandom.uuid_v7
    keep(id, { title: "Better" }, @article)
    assert_response :no_content
    keep(other, { title: "New one" })
    api_get "/admin/autosaves?article_id=#{@article.id}"
    assert_equal [ [ id, "Better" ] ], json.map { |copy| copy.values_at("id", "title") }
    api_get "/admin/autosaves"
    assert_equal [ other ], json.pluck("id")
    assert_equal "Hello world", @article.reload.title

    api_patch "/admin/articles/#{@article.id}", { autosave_id: id, article: { title: "" } }
    assert Autosave.exists?(id)
    api_patch "/admin/articles/#{@article.id}", { autosave_id: id, article: { title: "Better" } }
    assert_not Autosave.exists?(id)

    log_in @boss
    keep(other, { title: "Stolen" })
    assert_response :not_found
    api_delete "/admin/autosaves/#{other}"
    assert_response :not_found
    api_get "/admin/autosaves"
    assert_empty json
    keep("nonsense", { title: "x" })
    assert_response :not_found
    keep(SecureRandom.uuid_v7, { body: "x" * (Autosave::MAX_BYTES + 1) })
    assert_response :content_too_large
    assert_equal "New one", Autosave.find(other).title
  end

  test "moderating comments" do
    log_in @ann
    comment = create_comment(@article, approved: false)
    api_post "/admin/comments/#{comment.id}/approve"
    assert comment.reload.approved
    api_post "/admin/comments/#{comment.id}/unapprove"
    assert_not comment.reload.approved
    api_patch "/admin/comments/#{comment.id}", { comment: { body: "Edited" } }
    assert_includes json["body_html"], "Edited"
    api_delete "/admin/comments/purge", { ids: [ comment.id ] }
    assert_equal 1, json["deleted"]
    api_post "/admin/articles/#{@article.id}/comments", { comment: { body: "Thanks" } }
    assert_equal [ "ann", true ], json.values_at("author", "approved")
  end

  test "sections can be created, reordered and deleted" do
    log_in @boss
    api_post "/admin/sections", { section: { name: "Our Work", paged: true, articles_per_page: 5 } }
    section = @site.sections.find_by!(path: "our-work")
    api_put "/admin/sections/order", { ids: [ section.id, @site.home_section.id ] }
    assert_equal [ "Our Work", "Home" ], @site.reload.sections.map(&:name)
    api_delete "/admin/sections/#{@site.home_section.id}"
    assert_response :unprocessable_content
    api_delete "/admin/sections/#{section.id}"
    assert_equal [ "Home" ], @site.reload.sections.map(&:name)
    [ { paged: nil }, { path: nil }, { articles_per_page: nil }, { archive_path: nil } ].each do |missing|
      api_post "/admin/sections", { section: { name: "Gaps", paged: true }.merge(missing) }
      assert_includes [ 201, 422 ], response.status, missing.to_s
    end
    %w[admin api/docs rails _app].each do |path|
      api_post "/admin/sections", { section: { name: "x", path: } }
      assert_response :unprocessable_content, path
    end
  end

  test "uploading, attaching and publishing a podcast" do
    log_in @ann
    post "/api/v1/admin/assets", params: { file: file("one.mp3", "audio/mpeg", "ID3"), tag_list: "show" }, headers: CLIENT
    assert_response :created
    assert_equal [ "audio", "show", "one.mp3" ], json.values_at("kind", "tag_list", "title")
    id = json["id"]
    api_put "/admin/articles/#{@article.id}/assets/#{id}", { label: "podcast" }
    get "/feed/atom.xml"
    enclosure = Nokogiri::XML(response.body).at_css("link[rel=enclosure]")
    assert_equal "3", enclosure["length"]
    get enclosure["href"]
    assert_equal "ID3", response.body
    api_get "/admin/articles/#{@article.id}"
    assert_equal [ "podcast" ], json["assets"].pluck("label")
    api_delete "/admin/articles/#{@article.id}/assets/#{id}"
    assert_empty @article.reload.assets
    api_delete "/admin/assets/#{upload("boss.txt", "text/plain", user: @boss).id}"
    assert_response :forbidden
  end

  test "users, settings, redirects and sites" do
    log_in @root
    api_post "/admin/users", { user: { login: "new", email: "new@example.com", password: "long enough", password_confirmation: "long enough" } }
    assert_response :created
    api_post "/admin/users/#{json['id']}/toggle_admin"
    assert json["site_admin"]
    api_delete "/admin/users/#{json['id']}"
    assert_not User.find_by!(login: "new").enabled?
    api_delete "/admin/users/#{@root.id}"
    assert_response :forbidden

    api_patch "/admin/settings", { site: { title: "Renamed", permalink_style: "articles/:permalink", host: "x.example" } }
    assert_equal [ "Renamed", "www.example.com" ], @site.reload.then { |site| [ site.title, site.host ] }
    api_get "/page", { path: "/articles/hello-world" }
    assert_equal "single", json["type"]
    api_patch "/admin/settings", { site: { title: "" } }
    assert_response :unprocessable_content

    api_post "/admin/redirects", { redirect: { source: "old", target: "javascript:x" } }
    assert_response :unprocessable_content
    api_post "/admin/redirects", { redirect: { source: "old", target: "/new" } }
    api_delete "/admin/redirects/#{json['id']}"
    assert_equal 0, @site.redirects.count

    api_post "/admin/sites", { site: { title: "Two", host: "two.example", timezone: "UTC" } }
    two = json["id"]
    api_delete "/admin/sites/#{two}", { confirm_host: "wrong" }
    assert Site.exists?(two)
    api_delete "/admin/sites/#{two}", { confirm_host: "two.example" }
    assert Site.find(two).trashed?
  end

  test "the activity feed needs a password" do
    get "/admin/overview.xml"
    assert_response :unauthorized
    get "/admin/overview.xml", headers: { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("ann", TestData::PASSWORD) }
    assert_response :success
    assert_equal "http://www.example.com/admin/articles/#{@article.id}", Nokogiri::XML(response.body, &:strict).at_css("entry link")["href"]
  end

  private

  def keep(id, fields, article = nil) = api_put("/admin/autosaves/#{id}", { article_id: article&.id, article: fields })
  def file(name, type, data) = Rack::Test::UploadedFile.new(StringIO.new(data), type, original_filename: name)

  def upload(filename, content_type, user: @ann)
    @site.assets.create!(file: { io: StringIO.new("hello"), filename:, content_type: }, user:)
  end
end
