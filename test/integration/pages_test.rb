require "test_helper"

class PagesTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site(subtitle: "Notes on tea")
    @ann = create_user("ann", site: @site)
    @article = create_article(@site, @ann, title: "Tea <notes>", tag_list: "tea", body: "First words. ![x](/images/a.png)")
    @path = @site.article_path(@article)
  end

  test "every kind of address" do
    pages = @site.sections.create!(name: "About", paged: true)
    %w[One Two].each { |title| create_article(@site, @ann, title:, section: pages) }
    { "/" => "list", @path => "single", "/about" => "page", "/about/two" => "page", "/archives" => "archive", "/archives/2001/2" => "archive",
      "/tags" => "tag", "/tags/tea" => "tag", "/search" => "search" }.each do |path, type|
      page(path)
      assert_response :success, path
      assert_equal type, json["type"], path
      assert_equal "Test site", json["site"]["title"]
    end
    page("/about/two")
    assert_equal [ [ "/about", false ], [ "/about/two", true ] ], json["pages"].map { |item| item.values_at("url", "current") }
    assert_equal "Two", json["article"]["title"]
    page("/tags/tea")
    assert_equal [ "Tea <notes>" ], json["articles"].pluck("title")
    page("/")
    assert_equal [ "/archives/#{@article.published_at.utc.year}/#{@article.published_at.utc.month}" ], json["site"]["months"].pluck("url")
  end

  test "unknown pages, drafts, scheduled articles and XML addresses are 404 but still carry the site" do
    later = create_article(@site, @ann, title: "Later", published_at: 1.day.from_now)
    [ "/nope", "/a//b", @site.article_path(later), "/2026/13/45/x", "#{@path}/comments.xml", "/search/x" ].each do |path|
      page(path)
      assert_response :not_found, path
      assert_equal [ "error", true, "Test site" ], [ json["type"], json["meta"]["noindex"], json["site"]["title"] ], path
    end
    assert_no_match "Later", response.body
  end

  test "excerpts in lists, the whole text on the article's own page" do
    @article.update!(excerpt: "Short", body: "Long")
    page("/")
    assert_equal [ "<p>Short</p>", true ], json["articles"].first.values_at("content_html", "has_more")
    page(@path)
    assert_equal "<p>Long</p>", json["article"]["content_html"]
  end

  test "search is paged" do
    @site.update!(articles_per_page: 1)
    create_article(@site, @ann, title: "Tea again")
    api_get "/page", { path: "/search", q: "tea" }
    assert_equal [ 2, nil, "/search?page=2&q=tea" ], json.values_at("total", "previous_url", "next_url")
  end

  test "what search engines are told" do
    page(@path)
    assert_equal({ "title" => "Tea <notes>", "description" => "First words.", "canonical_url" => "http://www.example.com#{@path}",
                   "type" => "article", "image_url" => "http://www.example.com/images/a.png", "noindex" => false },
                 json["meta"].except("published_at"))
    @article.update!(meta_description: "Chosen")
    page(@path)
    assert_equal "Chosen", json["meta"]["description"]
    page("/")
    assert_equal [ "Notes on tea", "website", "http://www.example.com/" ], json["meta"].values_at("description", "type", "canonical_url")
  end

  test "forged hosts never reach absolute addresses" do
    host! "evil.example"
    page(@path)
    assert_no_match "evil.example", response.body
    [ "/sitemap.xml", "/robots.txt", "/feed/atom.xml", "#{@path}/changes.xml" ].each do |path|
      get path
      assert_response :success, path
      assert_no_match "evil.example", response.body, path
    end
  end

  test "sites don't see each other's content" do
    create_site(host: "other.example", title: "Other")
    host! "other.example"
    page("/")
    assert_equal [ "Other", [] ], [ json["site"]["title"], json["articles"] ]
    page(@path)
    assert_response :not_found
  end

  test "the client's forwarded host chooses the site" do
    create_site(host: "other.example", title: "Other")
    get "/api/v1/page", params: { path: "/" }, headers: { "X-Forwarded-Host" => "other.example" }
    assert_equal "Other", json["site"]["title"]
  end

  test "cached pages refresh when content changes, and answer 304 otherwise" do
    with_cache do
      page("/")
      etag = response.headers["ETag"]
      get "/api/v1/page", params: { path: "/" }, headers: { "If-None-Match" => etag }
      assert_response :not_modified
      @article.update!(title: "Coffee")
      page("/")
      assert_equal "Coffee", json["articles"].first["title"]

      soon = create_article(@site, @ann, title: "Scheduled", published_at: 2.minutes.from_now)
      page("/")
      assert_no_match "Scheduled", response.body
      travel_to(soon.published_at + 1.second) { page("/") }
      assert_match "Scheduled", response.body
    end
  end

  test "moved articles redirect without chains or loops, and new ones take over" do
    comment = create_comment(@article)
    @article.update!(permalink: "second")
    second = @site.article_path(@article)
    @article.update!(permalink: "third")
    third = @site.article_path(@article)
    [ @path, second ].each { |path| assert_moved path, third }
    assert_moved "#{@path}/comments/#{comment.id}", "#{third}/comments/#{comment.id}"
    get "#{@path}/comments.xml"
    assert_redirected_to "http://www.example.com#{third}/comments.xml"

    @article.update!(permalink: "tea-notes")
    page(@path)
    assert_equal "single", json["type"]
    [ second, third ].each { |path| assert_moved path, @path }

    @article.update!(permalink: "elsewhere")
    fresh = create_article(@site, @ann, title: "Tea notes", published_at: @article.published_at)
    page(@site.article_path(fresh))
    assert_equal fresh.id, json["article"]["id"]
  end

  test "pages in a section redirect, drafts don't, manual redirects win" do
    pages = @site.sections.create!(name: "About", paged: true)
    create_article(@site, @ann, title: "Front", section: pages)
    team = create_article(@site, @ann, title: "Team", section: pages)
    team.update!(permalink: "people")
    assert_moved "/about/team", "/about/people"

    draft = create_article(@site, @ann, title: "Draft", published_at: nil)
    assert_no_difference(-> { Redirect.count }) { draft.update!(permalink: "other", published_at: Time.current) }

    @site.redirects.create!(source: @path, target: "https://elsewhere.example/x")
    @article.update!(permalink: "second")
    assert_moved @path, "https://elsewhere.example/x"
  end

  test "feeds and the sitemap are valid and agree with canonical addresses" do
    pages = @site.sections.create!(name: "About", paged: true)
    first, second = %w[One Two].map { |title| create_article(@site, @ann, title:, section: pages) }
    create_article(@site, @ann, title: "Draft", published_at: nil)
    create_comment(@article)
    [ "/feed/atom.xml", "/feed/about/atom.xml", "/feed/comments.xml", "/feed/all_comments.xml", "#{@path}/comments.xml", "#{@path}/changes.xml" ].each do |path|
      get path
      assert_response :success, path
      assert_operator Nokogiri::XML(response.body, &:strict).css("entry").size, :>=, 1, path
    end
    get "/feed/nope/atom.xml"
    assert_response :not_found
    get "/sitemap.xml"
    locations = Nokogiri::XML(response.body, &:strict).css("loc").map(&:text)
    assert_equal [ "/", "/about", @path, "/about/two" ].map { |path| "http://www.example.com#{path}" }.sort, locations.sort
    [ @article, first, second ].each { |article| assert_includes locations, "http://www.example.com#{@site.canonical_path(article)}" }
  end

  test "changes made while drafting stay out of the public history" do
    draft = create_article(@site, @ann, title: "Secret", body: "first thoughts", published_at: nil)
    draft.update!(body: "final", published_at: 1.minute.ago)
    get "#{@site.article_path(draft)}/changes.xml"
    assert_match "final", response.body
    assert_no_match "first thoughts", response.body
  end

  test "pictures are served in smaller sizes, and feeds keep them simple" do
    data = Vips::Image.black(900, 600, bands: 3).write_to_buffer(".jpg")
    asset = @site.assets.create!(file: { io: StringIO.new(data), filename: "a.jpg", content_type: "image/jpeg" })
    @article.update!(body: "![](#{asset.url})")
    page(@path)
    assert_equal "http://www.example.com#{asset.url}", json["meta"]["image_url"]
    get Nokogiri::HTML5.fragment(json["article"]["content_html"]).at_css("img")["srcset"].split.first
    assert_response :success
    assert_equal "image/webp", response.media_type
    get "/feed/atom.xml"
    content = Nokogiri::XML(response.body).at_css("entry content").text
    assert_includes content, %(src="http://www.example.com#{asset.url}")
    assert_no_match "srcset", content
  end

  test "without a site there's a hint" do
    Site.destroy_all
    page("/")
    assert_response :service_unavailable
  end

  private

  def page(path) = api_get("/page", { path: })

  def assert_moved(from, to)
    page(from)
    assert_equal({ "type" => "redirect", "location" => to }, json, from)
  end

  def with_cache
    original = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    yield
  ensure
    Rails.cache = original
  end
end
