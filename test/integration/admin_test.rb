require "test_helper"

class AdminTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    @ann = create_user("ann", site: @site)
    @boss = create_user("boss", site: @site, site_admin: true)
    @root = create_user("root", admin: true)
    @article = create_article(@site, @ann)
  end

  test "every page renders for a global administrator" do
    log_in @root
    create_comment(@article, approved: false)
    pages = @site.sections.create!(name: "Pages", paged: true)
    @article.sections << pages
    @site.redirects.create!(source: "a", target: "/b")
    asset = upload(@site, "note.txt", "text/plain")
    theme = @site.theme
    [ admin_root_path, admin_articles_path, admin_articles_path(q: "hello", filter: "title"), admin_articles_path(filter: "tags", q: "x"),
      admin_articles_path(filter: "draft"), admin_articles_path(section: pages.id), new_admin_article_path, edit_admin_article_path(@article),
      edit_admin_article_path(@article, version: 1), preview_admin_article_path(@article), admin_comments_path, admin_comments_path(filter: "all"),
      admin_article_comments_path(@article), edit_admin_article_comment_path(@article, Comment.last), admin_sections_path,
      edit_admin_section_path(pages), admin_assets_path, admin_assets_path(kind: "other", q: "note"), admin_assets_path(kind: "image"),
      new_admin_asset_path, edit_admin_asset_path(asset), admin_users_path, new_admin_user_path, edit_admin_user_path(@ann), admin_sites_path,
      new_admin_site_path, edit_admin_site_path(@site), edit_admin_settings_path, admin_redirects_path, admin_themes_path,
      admin_theme_files_path(theme), edit_admin_theme_file_path(theme, "main.css") ].each do |path|
      get path
      assert_response :success, path
    end
  end

  test "members write but don't administer" do
    log_in @ann
    [ admin_articles_path, admin_comments_path, admin_assets_path, edit_admin_user_path(@ann) ].each { |path| get path; assert_response :success, path }
    [ admin_sections_path, edit_admin_settings_path, admin_themes_path, admin_users_path, admin_sites_path, admin_redirects_path, edit_admin_user_path(@boss) ].each do |path|
      get path
      assert_redirected_to admin_root_path, path
    end
    theirs = create_article(@site, @boss, title: "Not mine")
    delete admin_article_path(theirs)
    assert Article.exists?(theirs.id)
    delete admin_article_path(@article)
    assert_not Article.exists?(@article.id)
  end

  test "site administrators can't touch global administrators or shared accounts" do
    log_in @boss
    patch admin_user_path(@root), params: { user: { password: "hijacked!", password_confirmation: "hijacked!" } }
    assert @root.reload.authenticate(TestData::PASSWORD)
    create_site(host: "other.example").memberships.create!(user: @ann)
    patch admin_user_path(@ann), params: { user: { email: "x@example.com" } }
    assert_equal "ann@example.com", @ann.reload.email
    patch admin_user_path(@boss), params: { user: { admin: "1", login: "boss2" } }
    assert_equal [ "boss2", false ], @boss.reload.then { |user| [ user.login, user.admin ] }
    get admin_sites_path
    assert_redirected_to admin_root_path
  end

  test "malformed ids are not found" do
    log_in @root
    [ "/admin/articles/1/edit", "/admin/sections/abc/edit", "/admin/sites/0/edit" ].each { |path| get path; assert_response :not_found, path }
    get admin_articles_path(section: "1")
    assert_response :success
  end

  test "another site's records are out of reach" do
    other = create_site(host: "other.example")
    foreign = create_article(other, @root, title: "Foreign")
    log_in @boss
    [ edit_admin_article_path(foreign), edit_admin_section_path(other.home_section) ].each { |path| get path; assert_response :not_found }
    patch admin_article_path(@article), params: { article: { title: "Mine", section_ids: [ other.home_section.id ] } }
    assert_empty @article.reload.sections
  end

  test "writing, scheduling in site time, drafting and revising an article" do
    @site.update!(timezone: "Asia/Jakarta")
    log_in @ann
    fields = { title: "New one", body: "x", filter: "markdown", comment_age: 7, tag_list: "a, b", published_at: "2030-01-01T07:00", section_ids: [ "", @site.home_section.id ] }
    post admin_articles_path, params: { article: fields }
    article = Article.find_by!(title: "New one")
    assert_redirected_to edit_admin_article_path(article)
    assert_equal Time.utc(2030, 1, 1), article.published_at
    assert_equal [ @ann, [ @site.home_section ], %w[a b] ], [ article.user, article.sections.to_a, article.tags.map(&:name) ]

    patch admin_article_path(article), params: { draft: "1", article: { body: "y", section_ids: [ "" ] } }
    assert_equal [ :draft, 2 ], article.reload.then { |a| [ a.status, a.version ] }
    assert_empty article.sections
    patch admin_article_path(article), params: { minor_edit: "1", article: { body: "z" } }
    assert_equal [ :published, 2 ], article.reload.then { |a| [ a.status, a.version ] }

    post admin_articles_path, params: { article: { title: "", body: "kept" } }
    assert_response :unprocessable_content
    assert_select "textarea", "kept"
  end

  test "moderating comments" do
    log_in @ann
    comment = create_comment(@article, approved: false)
    post approve_admin_comment_path(comment)
    assert comment.reload.approved
    post unapprove_admin_comment_path(comment)
    assert_not comment.reload.approved
    delete purge_admin_comments_path, params: { ids: [ comment.id ] }
    assert_not Comment.exists?(comment.id)
    post admin_article_comments_path(@article), params: { comment: { body: "Thanks" } }
    assert_equal [ "ann", true ], Comment.last.then { |c| [ c.author, c.approved ] }
  end

  test "sections can be created, reordered and deleted" do
    log_in @boss
    post admin_sections_path, params: { section: { name: "Our Work", path: "", paged: "true", articles_per_page: 5 } }
    section = @site.sections.find_by!(path: "our-work")
    post order_admin_sections_path, params: { ids: [ section.id, @site.home_section.id ] }
    assert_equal [ "Our Work", "Home" ], @site.reload.sections.map(&:name)
    delete admin_section_path(@site.home_section)
    delete admin_section_path(section)
    assert_equal [ "Home" ], @site.reload.sections.map(&:name)
  end

  test "uploading, attaching and publishing a podcast" do
    log_in @ann
    post admin_assets_path, params: { files: [ Rack::Test::UploadedFile.new(StringIO.new("ID3"), "audio/mpeg", original_filename: "one.mp3") ], tag_list: "show" }
    asset = @site.assets.last
    assert_equal [ "audio", %w[show] ], [ asset.kind, asset.tags.map(&:name) ]
    post admin_article_asset_assignments_path(@article), params: { asset_id: asset.id, label: "podcast" }
    get "/feed/atom.xml"
    enclosure = Nokogiri::XML(response.body).at_css("link[rel=enclosure]")
    assert_equal "3", enclosure["length"]
    get enclosure["href"]
    assert_response :success
    assert_equal "ID3", response.body
    delete admin_article_asset_assignments_path(@article, asset_id: asset.id)
    assert_empty @article.reload.assets
  end

  test "images get thumbnails" do
    log_in @ann
    asset = upload(@site, "icon.png", "image/png", Rails.public_path.join("icon.png").binread)
    get admin_assets_path
    get css_select(".thumb img").first["src"]
    assert_response :success
    assert_equal "image/png", response.media_type
    assert asset.image?
  end

  test "editing, importing, activating and deleting themes" do
    log_in @boss
    theme = @site.theme
    patch admin_theme_file_path(theme, "main.css"), params: { content: "body{}" }
    get "/stylesheets/main.css"
    assert_equal "body{}", response.body
    get export_admin_theme_path(theme)
    post admin_themes_path, params: { theme: Rack::Test::UploadedFile.new(StringIO.new(response.body), "application/zip", original_filename: "sea.zip") }
    post activate_admin_theme_path("sea")
    assert_equal "sea", @site.reload.theme.name
    delete admin_theme_path("sea")
    assert @site.find_theme("sea")
    delete admin_theme_path("default")
    assert_nil @site.find_theme("default")
    post admin_theme_files_path("sea"), params: { filename: "x.rb" }
    assert_equal 0, @site.theme.path.glob("**/*.rb").size
  end

  test "a template with a mistake isn't saved, and one broken on disk doesn't leak details" do
    log_in @boss
    patch admin_theme_file_path(@site.theme, "section.liquid"), params: { content: "{% if %}oops" }
    assert_response :unprocessable_content
    assert_select "textarea", /oops/
    get "/"
    assert_response :success

    @site.theme.find("section.liquid").write("{% if %}oops")
    @site.touch
    get "/"
    assert_response :internal_server_error
    assert_no_match "Liquid", response.body
    get edit_admin_theme_file_path(@site.theme, "section.liquid")
    assert_response :success
  end

  test "settings and sites" do
    log_in @root
    patch admin_settings_path, params: { site: { title: "Renamed", permalink_style: "articles/:permalink" } }
    get "/articles/hello-world"
    assert_response :success
    patch admin_settings_path, params: { site: { title: "" } }
    assert_response :unprocessable_content
    post admin_sites_path, params: { site: { title: "Two", host: "two.example", timezone: "UTC" } }
    two = Site.find_by!(host: "two.example")
    delete admin_site_path(two), params: { confirm_host: "wrong" }
    assert Site.exists?(two.id)
    delete admin_site_path(two), params: { confirm_host: "two.example" }
    assert_not Site.exists?(two.id)
    assert_not two.themes_path.exist?
  end

  test "the activity feed needs a password" do
    get admin_overview_feed_path
    assert_response :unauthorized
    get admin_overview_feed_path, headers: { "Authorization" => ActionController::HttpAuthentication::Basic.encode_credentials("ann", TestData::PASSWORD) }
    assert_response :success
    assert_equal "feed", Nokogiri::XML(response.body, &:strict).root.name
  end

  private

  def upload(site, filename, content_type, data = "hello")
    site.assets.create!(file: { io: StringIO.new(data), filename:, content_type: }, user: @ann)
  end
end
