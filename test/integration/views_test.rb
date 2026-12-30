require "test_helper"

class ViewsTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site(timezone: "Asia/Jakarta")
    @ann = create_user("ann", site: @site)
    @one, @two = %w[One Two].map { |title| create_article(@site, @ann, title:) }
  end

  test "batches add up per day, in each site's own time zone" do
    other = create_article(create_site(host: "other.example", timezone: "UTC"), @ann, title: "Elsewhere")
    travel_database_to("2026-03-01 20:00:00+00") do
      count(@one => 2, other => 1)
      count(@one => 3)
    end
    assert_equal [ [ Date.new(2026, 3, 2), 5 ] ], @one.views.pluck(:viewed_on, :views)
    assert_equal [ [ Date.new(2026, 3, 1), 1 ] ], other.views.pluck(:viewed_on, :views)
  end

  test "nonsense is ignored and nothing else changes" do
    @two.trash!
    stamp, logs = @site.reload.updated_at, AuditLog.count
    api_post "/views", { views: { @one.id => 1, @two.id => 1, SecureRandom.uuid => 1, "x" => 1, @one.id.upcase => "9" } }
    assert_response :no_content
    [ { views: { @one.id => -5 } }, { views: { @one.id => 10**12 } }, { views: { @one.id => { "a" => 1 } } }, { views: [ 1 ] }, { views: "x" }, {} ].each do |body|
      api_post "/views", body
      assert_response :no_content, body.to_s
    end
    assert_equal({ @one.id => 1 }, ArticleView.totals)
    assert_equal [ stamp, logs ], [ @site.reload.updated_at, AuditLog.count ]
    api_post "/views", { views: (ArticleView::BATCH_LIMIT + 1).times.to_h { |n| [ n.to_s, 1 ] } }
    assert_response :content_too_large
    post "/api/v1/views", params: { views: { @one.id => 1 } }, as: :json
    assert_response :forbidden
  end

  test "the admin sees totals, days and what is read most" do
    log_in @ann
    count(@one => 2, @two => 7)
    today = Time.use_zone(@site.timezone) { Time.zone.today }
    @one.views.create!(viewed_on: today - 20, views: 100)
    @one.views.create!(viewed_on: today - 400, views: 1000)

    api_get "/admin/articles?sort=views"
    assert_equal [ [ "One", 1102 ], [ "Two", 7 ] ], json["items"].map { |row| row.values_at("title", "views") }
    api_get "/admin/articles/#{@one.id}/views"
    assert_equal [ 1102, 30, 102 ], [ json["total"], json["days"].size, json["days"].sum { |day| day["views"] } ]
    assert_equal [ today.iso8601, 2 ], json["days"].last.values_at("date", "views")
    api_get "/admin/overview"
    assert_equal [ [ "Two", 7 ], [ "One", 2 ] ], json["most_read"].map { |row| row.values_at("title", "views") }
  end

  test "views are private and belong to one site" do
    count(@one => 3)
    api_get "/page", { path: @site.article_path(@one) }
    assert_no_match(/views/, response.body)
    api_get "/admin/articles/#{@one.id}/views"
    assert_response :unauthorized
    other = create_site(host: "other.example")
    host! "other.example"
    log_in create_user("bob", site: other)
    api_get "/admin/articles/#{@one.id}/views"
    assert_response :not_found
    api_get "/admin/overview"
    assert_empty json["most_read"]
  end

  private

  def count(views) = ArticleView.add(views.transform_keys(&:id))

  # PostgreSQL decides the day, so its clock is what has to move.
  def travel_database_to(time)
    connection = ArticleView.connection
    connection.execute("CREATE SCHEMA clock; CREATE FUNCTION clock.now() RETURNS timestamptz LANGUAGE sql AS $$ SELECT '#{time}'::timestamptz $$; SET LOCAL search_path = clock, public, pg_catalog")
    yield
  ensure
    connection.execute("SET LOCAL search_path = public; DROP SCHEMA clock CASCADE")
  end
end
