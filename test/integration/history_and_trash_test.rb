require "test_helper"

class HistoryAndTrashTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    @other = create_site(host: "other.example", title: "Other")
    @ann = create_user("ann", site: @site)
    @bob = create_user("bob", site: @site)
    @boss = create_user("boss", site: @site, site_admin: true)
    @root = create_user("root", admin: true)
    @article = create_article(@site, @ann, title: "First")
    AuditLog.delete_all
  end

  test "history shows who changed what, newest first" do
    Audit.as(@ann) { @article.update!(title: "Second", body: "y" * 900) }
    @article.update!(comment_age: 1)
    log_in @boss
    api_get "/admin/history?table=articles&row_id=#{@article.id}"
    latest, earlier = json["items"]
    assert_equal [ nil, "update", "Second", [ { "field" => "comment_age", "old" => 30, "new" => 1 } ] ], latest.values_at("user", "action", "name", "changes")
    assert_equal "ann", earlier["user"]
    title = earlier["changes"].find { |change| change["field"] == "title" }
    assert_equal %w[First Second], title.values_at("old", "new")
    assert_equal History::VALUE_LIMIT, earlier["changes"].find { |change| change["field"] == "body" }["new"].size
  end

  test "history can be filtered and paged without gaps or repeats" do
    35.times { |n| Audit.as(n.even? ? @ann : @bob) { @article.update_columns(comment_age: n + 100) } }
    log_in @boss
    ids = []
    before = nil
    loop do
      api_get "/admin/history?table=articles&before=#{before}"
      ids += json["items"].pluck("id")
      before = json["next"] or break
    end
    assert_equal [ 35, 35 ], [ ids.size, ids.uniq.size ]
    api_get "/admin/history?user_id=#{@bob.id}"
    assert_equal [ "bob" ], json["items"].pluck("user").uniq
    @article.trash!
    api_get "/admin/history?kind=trash"
    assert_equal [ [ "trash", "First" ] ], json["items"].map { |item| item.values_at("action", "name") }
    api_get "/admin/history?row_id=nonsense"
    assert_empty json["items"]
  end

  test "history stays within the site, and accounts are for global administrators" do
    foreign = create_article(@other, @root, title: "Foreign")
    @bob.update!(email: "moved@example.com")
    log_in @ann
    api_get "/admin/history"
    assert_response :forbidden

    log_in @boss
    api_get "/admin/history"
    assert_no_match(/Foreign|moved@example.com/, response.body)
    foreign_log = AuditLog.find_by!(row_id: foreign.id)
    api_get "/admin/history?before=#{foreign_log.id}&table=articles"
    assert_no_match "Foreign", response.body

    log_in @root
    api_get "/admin/history?table=users"
    assert_match "moved@example.com", response.body
    api_get "/admin/history"
    assert_no_match "Foreign", response.body
  end

  test "names of removed rows come from the log" do
    @article.trash!
    @article.destroy!
    log_in @boss
    api_get "/admin/history?table=articles"
    assert_equal [ %w[delete First], %w[trash First] ], json["items"].map { |item| item.values_at("action", "name") }
    assert_empty json["items"].last["changes"]
  end

  test "each type can be listed and restored" do
    asset = @site.assets.create!(user: @ann, file: { io: StringIO.new("x"), filename: "a.txt", content_type: "text/plain" })
    items = { "articles" => create_article(@site, @ann, title: "Gone"), "comments" => create_comment(@article), "assets" => asset,
              "sections" => @site.sections.create!(name: "About", path: "about"), "redirects" => @site.redirects.create!(source: "old", target: "/new"),
              "sites" => @other }
    Audit.as(@boss) { items.each_value(&:trash!) }
    log_in @root
    items.each do |type, item|
      api_get "/admin/trash?type=#{type}"
      assert_equal [ [ item.id, "boss", true ] ], json["items"].map { |row| row.values_at("id", "deleted_by", "can_remove") }, type
      assert_equal items.keys, json["types"]
      api_patch "/admin/trash/#{item.id}?type=#{type}"
      assert_response :success, type
      assert_not item.reload.trashed?, type
    end
  end

  test "the trash follows everyone's rights" do
    mine, theirs = [ @ann, @bob ].map { |user| create_article(@site, user, title: "By #{user.login}") }
    section = @site.sections.create!(name: "About", path: "about")
    foreign = create_article(@other, @root)
    [ mine, theirs, section, foreign, @other ].each(&:trash!)

    log_in @ann
    api_get "/admin/trash"
    assert_equal %w[articles comments assets], json["types"]
    assert_equal({ mine.id => true, theirs.id => false }, json["items"].to_h { |row| row.values_at("id", "can_remove") })
    %w[sections redirects sites].each { |type| api_get "/admin/trash?type=#{type}"; assert_response :forbidden, type }
    api_patch "/admin/trash/#{section.id}?type=sections"
    assert_response :forbidden
    api_patch "/admin/trash/#{theirs.id}"
    assert_response :forbidden

    log_in @boss
    api_get "/admin/trash?type=sites"
    assert_response :forbidden
    api_patch "/admin/trash/#{foreign.id}"
    assert_response :not_found
    api_delete "/admin/trash/#{section.id}?type=sections"
    assert_not Section.exists?(section.id)
    api_get "/admin/trash?type=users"
    assert_response :not_found

    log_in @root
    api_delete "/admin/trash/#{@other.id}?type=sites"
    assert_response :forbidden
    assert Site.exists?(@other.id)
  end

  test "restoring explains when an address has been taken" do
    old = @site.sections.create!(name: "About", path: "about")
    old.trash!
    @site.sections.create!(name: "New about", path: "about")
    log_in @boss
    api_patch "/admin/trash/#{old.id}?type=sections"
    assert_response :unprocessable_content
    assert_match "Path has already been taken", json["error"]
    assert old.reload.trashed?
  end

  test "a comment waits for its article" do
    create_comment(@article).trash!
    @article.trash!
    log_in @boss
    api_get "/admin/trash?type=comments"
    assert_empty json["items"]
  end
end
