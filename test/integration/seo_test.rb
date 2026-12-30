require "test_helper"

class SeoTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site(subtitle: "Notes on tea")
    @ann = create_user("ann", site: @site)
    @article = create_article(@site, @ann, title: %(Tea "&" me), body: "First words. ![x](/images/a.png)")
    @path = @site.article_path(@article)
  end

  test "articles describe themselves" do
    get @path
    assert_equal "http://www.example.com#{@path}", css_select("link[rel=canonical]").first["href"]
    assert_equal [ %(Tea "&" me), "article", "http://www.example.com/images/a.png", "First words." ],
                 %w[og:title og:type og:image og:description].map { |name| property(name) }
    @article.update!(meta_description: "Chosen <words>")
    get @path
    assert_equal "Chosen <words>", css_select("meta[name=description]").first["content"]
    assert_select "head meta[name=robots]", 0
  end

  test "sections and hidden pages" do
    get "/"
    assert_equal [ "Notes on tea", "website" ], [ property("og:description"), property("og:type") ]
    [ "/search?q=tea", "/nope" ].each do |path|
      get path
      assert_equal "noindex", css_select("meta[name=robots]").first["content"], path
      assert_select "link[rel=canonical]", 0
    end
  end

  test "pages have one canonical address, which the sitemap agrees with" do
    pages = @site.sections.create!(name: "About", paged: true)
    first, second = %w[One Two].map { |title| create_article(@site, @ann, title:, section: pages) }
    draft = create_article(@site, @ann, title: "Draft", published_at: nil)
    later = create_article(@site, @ann, title: "Later", published_at: 1.day.from_now)

    get @site.article_path(second)
    assert_equal "http://www.example.com/about/two", css_select("link[rel=canonical]").first["href"]

    get "/sitemap.xml"
    assert_response :success
    locations = Nokogiri::XML(response.body, &:strict).css("loc").map(&:text)
    expected = [ "/", "/about", @path, "/about/two" ].map { |path| "http://www.example.com#{path}" }
    assert_equal expected.sort, locations.sort
    [ @article, first, second ].each { |article| assert_includes locations, "http://www.example.com#{@site.canonical_path(article)}" }
    assert_no_match(/#{draft.permalink}|#{later.permalink}/, response.body)
  end

  test "a forged host never reaches canonical links, the sitemap or robots.txt" do
    host! "evil.example"
    [ @path, "/sitemap.xml", "/robots.txt" ].each do |path|
      get path
      assert_no_match "evil.example", response.body, path
      assert_match "http://www.example.com", response.body, path
    end
  end

  test "tags a theme writes itself are kept and not repeated" do
    @site.theme.write("layout.liquid", %(<html><head><title>x</title><link rel="canonical" href="/mine"></head><body>{{ content_for_layout }}</body></html>))
    get @path
    assert_equal [ "/mine" ], css_select("link[rel=canonical]").map { |link| link["href"] }
    assert_equal "article", property("og:type")
  end

  private

  def property(name) = css_select("meta[property='#{name}']").first&.[]("content")
end
