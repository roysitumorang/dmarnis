require "test_helper"

class AuditTest < ActionDispatch::IntegrationTest
  SIX = %w[created_by created_at updated_by updated_at deleted_by deleted_at].freeze
  CONTENT = %w[sites users sections articles comments assets redirects].freeze
  LINKS = %w[memberships tags taggings assigned_sections assigned_assets].freeze

  setup do
    @site = create_site
    @ann = create_user("ann", site: @site, site_admin: true)
    @bob = create_user("bob", site: @site)
    @article = create_article(@site, @ann)
    AuditLog.delete_all
  end

  test "every timestamp has a time zone, and the columns and triggers are in place" do
    connection = ActiveRecord::Base.connection
    connection.tables.each do |table|
      plain = connection.columns(table).select { |column| column.sql_type.start_with?("timestamp") && !column.sql_type.include?("with time zone") }
      assert_empty plain.map(&:name), table
    end
    (CONTENT + LINKS).each do |table|
      expected = CONTENT.include?(table) ? SIX : SIX.first(4)
      assert_empty expected - connection.columns(table).map(&:name), table
      triggers = connection.select_values("SELECT tgname FROM pg_trigger WHERE tgrelid = '#{table}'::regclass AND NOT tgisinternal")
      assert_equal %w[audit stamp], triggers.sort, table
    end
  end

  test "each person is credited for what they did" do
    log_in @bob
    api_post "/admin/articles", { article: { title: "By Bob", body: "x", tag_list: "tea" } }
    article = Article.find(json["id"])
    assert_equal [ @bob.id, @bob.id, nil ], people(article)
    assert_equal [ @bob.id ], article.taggings.pluck(:created_by)

    log_in @ann
    api_patch "/admin/articles/#{article.id}", { article: { title: "Edited" } }
    assert_equal [ @bob.id, @ann.id, nil ], people(article)
    api_delete "/admin/articles/#{article.id}"
    assert_equal [ @bob.id, @ann.id, @ann.id ], people(article)
    api_patch "/admin/trash/#{article.id}"
    assert_equal [ @bob.id, @ann.id, nil ], people(article)
    assert_equal [ [ "create", @bob.id ], [ "update", @ann.id ], [ "trash", @ann.id ], [ "restore", @ann.id ] ],
                 logs(article).map { |log| [ log.action, log.user_id ] }
    assert_equal({ "title" => "By Bob" }, logs(article).second.old_values.slice("title"))
    assert_equal [ @site.id ], logs(article).map(&:site_id).uniq
  end

  test "nobody is credited after a request, and visitors never are" do
    log_in @ann
    api_patch "/admin/articles/#{@article.id}", { article: { title: "Edited" } }
    assert_nil Audit.current
    @article.reload.update!(title: "By the system")
    assert_nil @article.reload.updated_by
    reset!
    api_post "/comments", { article_id: @article.id, comment: { author: "Vic", body: "Hi" } }
    assert_equal [ nil, nil, nil ], people(Comment.last)
  end

  test "a failed request changes and logs nothing" do
    log_in @ann
    before = AuditLog.count
    api_patch "/admin/articles/#{@article.id}", { article: { title: "" } }
    assert_response :unprocessable_content
    assert_equal before, AuditLog.count
  end

  test "bulk updates and plain SQL are stamped and logged too" do
    old = @article.updated_at
    Audit.as(@bob) { Article.where(id: @article.id).update_all(comment_age: 5) }
    assert_equal @bob.id, @article.reload.updated_by
    assert_operator @article.updated_at, :>, old
    Article.connection.execute("UPDATE articles SET comment_age = 6 WHERE id = '#{@article.id}'")
    assert_equal [ [ { "comment_age" => 30 }, { "comment_age" => 5 } ], [ { "comment_age" => 5 }, { "comment_age" => 6 } ] ],
                 logs(@article).map { |log| [ log.old_values, log.new_values ] }
  end

  test "touches and worked-out columns are not changes" do
    Audit.as(@bob) do
      @site.touch
      @article.rerender!
      @article.refresh_comments_count!
    end
    assert_equal 0, AuditLog.count
    assert_nil @article.reload.updated_by
  end

  test "secrets are never written to the log" do
    Audit.as(@ann) do
      @bob.update!(password: "a new password")
      @site.update!(akismet_key: "topsecret")
      create_user("carl")
    end
    text = AuditLog.all.map { |log| [ log.old_values, log.new_values ] }.to_json
    assert_no_match(/topsecret|\$2a\$/, text)
    assert_equal({ "password_digest" => "[hidden]" }, logs(@bob).sole.new_values)
  end

  test "cascades are logged, and the log outlives the rows" do
    comment = create_comment(@article)
    Audit.as(@ann) { Article.connection.execute("DELETE FROM articles WHERE id = '#{@article.id}'") }
    assert_equal [ "delete", @ann.id, "Nice" ], logs(comment).last.then { |log| [ log.action, log.user_id, log.old_values["body"] ] }
  end

  test "deleted content is hidden, its address is free, and it can be restored for a month" do
    log_in @ann
    comment = create_comment(@article)
    section = @site.sections.create!(name: "About", path: "about")
    redirect = @site.redirects.create!(source: "old", target: "/new")
    api_delete "/admin/comments/#{comment.id}"
    api_delete "/admin/sections/#{section.id}"
    api_delete "/admin/redirects/#{redirect.id}"
    assert_equal [ @ann.id ] * 3, [ comment, section, redirect ].map { |record| record.reload.deleted_by }
    assert_equal 0, @article.reload.comments_count

    api_get "/page", { path: @site.article_path(@article) }
    assert_empty json["article"]["comments"]
    %w[comments sections redirects overview].each { |name| api_get "/admin/#{name}"; assert_no_match(/Visitor|About|"old"/, response.body, name) }
    api_get "/page", { path: "/about" }
    assert_response :not_found
    get "/feed/all_comments.xml"
    assert_no_match "Visitor", response.body

    @site.sections.create!(name: "About", path: "about")
    @site.redirects.create!(source: "old", target: "/other")
    assert_raises(ActiveRecord::RecordInvalid) { section.reload.restore! }
    comment.reload.restore!
    assert_equal 1, @article.reload.comments_count

    travel(31.days) { PurgeJob.perform_now }
    assert_equal [ false, false, true ], [ Section.exists?(section.id), Redirect.exists?(redirect.id), Comment.exists?(comment.id) ]
  end

  test "a deleted file can't be downloaded any more" do
    log_in @ann
    data = Vips::Image.black(600, 400, bands: 3).write_to_buffer(".png")
    asset = @site.assets.create!(user: @ann, file: { io: StringIO.new(data), filename: "a.png", content_type: "image/png" })
    small = Rails.application.routes.url_helpers.rails_storage_proxy_path(asset.thumbnail, only_path: true)
    [ asset.url, small ].each { |url| get url; assert_response :success }
    api_delete "/admin/assets/#{asset.id}"
    [ asset.url, small, asset.url.sub("/proxy/", "/redirect/") ].each { |url| get url; assert_response :not_found, url }
    asset.reload.restore!
    get asset.url
    assert_response :success
  end

  test "a deleted site goes offline and frees its host" do
    root = create_user("root", admin: true)
    two = create_site(host: "two.example", title: "Two")
    article = create_article(two, root)
    log_in root
    api_delete "/admin/sites/#{two.id}", { confirm_host: "two.example" }
    assert_equal root.id, two.reload.deleted_by
    assert_equal @site, Site.for_host("two.example")
    create_site(host: "two.example")
    travel(31.days) { PurgeJob.perform_now }
    assert_not Site.exists?(two.id)
    assert_not Article.exists?(article.id)
  end

  test "the log is kept for a year" do
    2.times { |n| AuditLog.insert!({ table_name: "sites", row_id: @site.id, action: "update", created_at: (n * 366).days.ago }) }
    AuditLog.purge_expired
    assert_equal 1, AuditLog.count
  end

  private

  def people(record) = record.reload.then { |row| [ row.created_by, row.updated_by, row.deleted_by ] }
  def logs(record) = AuditLog.where(table_name: record.class.table_name, row_id: record.id).oldest_first.to_a
end
