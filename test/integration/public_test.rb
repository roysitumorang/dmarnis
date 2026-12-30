require "test_helper"

class PublicTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    @ann = create_user("ann", site: @site)
    @article = create_article(@site, @ann, title: "Tea <notes>", tag_list: "tea")
    @path = @site.article_path(@article)
  end

  test "every kind of page renders without Liquid errors" do
    pages = @site.sections.create!(name: "About", paged: true)
    create_article(@site, @ann, title: "First page", section: pages)
    create_article(@site, @ann, title: "Second page", section: pages)
    create_comment(@article)
    [ "/", @path, "/about", "/about/second-page", "/archives", "/archives/2001/2", "/tags", "/tags/tea", "/search?q=tea", "/search" ].each do |path|
      get path
      assert_response :success, path
      assert_no_match(/Liquid (syntax )?error/, response.body, path)
    end
    get "/about/second-page"
    assert_select "nav.pages a.selected", "Second page"
    get "/"
    assert_select "h2 a", "Tea <notes>"
    assert_select ".masthead a.selected", "Home"
  end

  test "unknown pages, drafts and scheduled articles are 404" do
    draft = create_article(@site, @ann, title: "Later", published_at: 1.day.from_now)
    [ "/nope", "/nope.php", "/a//b", @site.article_path(draft), "/feed/nope/atom.xml", "/2026/13/45/x" ].each do |path|
      get path
      assert_response :not_found, path
    end
    get "/"
    assert_no_match "Later", response.body
  end

  test "query text and tag names are escaped" do
    get "/search", params: { q: "<script>x" }
    assert_no_match "<script>x", response.body
    get "/tags/%3Cscript%3Ex"
    assert_no_match "<script>x", response.body
  end

  test "search is paged" do
    @site.update!(articles_per_page: 1)
    create_article(@site, @ann, title: "Tea again")
    get "/search", params: { q: "tea" }
    assert_select "main a[href='/search?page=2&q=tea']"
  end

  test "sites don't see each other's content" do
    other = create_site(host: "other.example", title: "Other")
    host! "other.example"
    get "/"
    assert_select "a.name", "Other"
    assert_no_match "Tea", response.body
    get @path
    assert_response :not_found
    assert other
  end

  test "cached pages refresh when content changes, and answer 304 otherwise" do
    with_cache do
      get "/"
      etag = response.headers["ETag"]
      get "/", headers: { "If-None-Match" => etag }
      assert_response :not_modified
      @article.update!(title: "Coffee")
      get "/", headers: { "If-None-Match" => etag }
      assert_response :success
      assert_match "Coffee", response.body

      soon = create_article(@site, @ann, title: "Scheduled", published_at: 2.minutes.from_now)
      get "/"
      assert_no_match "Scheduled", response.body
      travel_to(soon.published_at + 1.second) { get "/" }
      assert_match "Scheduled", response.body
    end
  end

  test "feeds are valid XML with absolute links" do
    create_comment(@article)
    @article.update!(body: "[home](/)")
    [ "/feed/atom.xml", "/feed/comments.xml", "/feed/all_comments.xml", "#{@path}/comments.xml", "#{@path}/changes.xml" ].each do |path|
      get path
      assert_response :success, path
      document = Nokogiri::XML(response.body, &:strict)
      assert_equal "feed", document.root.name
      assert_operator document.css("entry").size, :>=, 1, path
    end
    get "/feed/atom.xml"
    assert_includes Nokogiri::XML(response.body).at_css("entry content").text, 'href="http://www.example.com/"'
  end

  test "pictures are served in smaller sizes, and feeds keep them simple" do
    data = Vips::Image.black(900, 600, bands: 3).write_to_buffer(".jpg")
    asset = @site.assets.create!(file: { io: StringIO.new(data), filename: "a.jpg", content_type: "image/jpeg" })
    source = Rails.application.routes.url_helpers.rails_storage_proxy_path(asset.file, only_path: true)
    @article.update!(body: "![](#{source})")
    get @path
    get css_select("article img").first["srcset"].split.first
    assert_response :success
    assert_equal "image/webp", response.media_type

    get @path
    assert_equal "http://www.example.com#{source}", css_select("meta[property='og:image']").first["content"]
    get "/feed/atom.xml"
    content = Nokogiri::XML(response.body).at_css("entry content").text
    assert_includes content, %(src="http://www.example.com#{source}")
    assert_no_match "srcset", content
  end

  test "changes made while drafting stay out of the public history" do
    draft = create_article(@site, @ann, title: "Secret", body: "first thoughts", published_at: nil)
    draft.update!(body: "final", published_at: 1.minute.ago)
    get "#{@site.article_path(draft)}/changes.xml"
    assert_response :success
    assert_no_match "first thoughts", response.body
  end

  test "theme files are served, templates are not" do
    get "/stylesheets/main.css"
    assert_response :success
    assert_equal "text/css", response.media_type
    [ "/images/layout.liquid", "/images/main.css", "/stylesheets/nope.css", "/stylesheets/..%2Fabout.yml" ].each do |path|
      get path
      assert_response :not_found, path
    end
  end

  test "article addresses can use the id" do
    @site.update!(permalink_style: "articles/:id")
    get "/articles/#{@article.id}"
    assert_response :success
    get "/articles/1"
    assert_response :not_found
  end

  test "redirects" do
    @site.redirects.create!(source: "old", target: "https://elsewhere.example/x")
    get "/old"
    assert_response :moved_permanently
    assert_redirected_to "https://elsewhere.example/x"
  end

  test "templates can't reach records" do
    @site.theme.write("section.liquid", "[{{ site.record }}{{ site.record.akismet_key }}{{ articles.first.record }}]")
    get "/"
    assert_match "[]", response.body
  end

  test "without a site there's a hint instead of an error" do
    Site.destroy_all
    get "/"
    assert_response :service_unavailable
  end

  private

  def with_cache
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    yield
  ensure
    Rails.cache = original
  end
end
