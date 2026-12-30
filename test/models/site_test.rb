require "test_helper"

class SiteTest < ActiveSupport::TestCase
  test "host lookup ignores www and falls back to the first site" do
    first = create_site(host: "one.example")
    second = create_site(host: "two.example")
    assert_equal second, Site.for_host("www.two.example")
    assert_equal first, Site.for_host("unknown.example")
  end

  test "the home section exists and can't be deleted, but goes with its site" do
    site = create_site
    assert_not site.home_section.destroy
    site.destroy!
    assert_equal 0, Section.count
  end

  test "bad settings are rejected" do
    site = create_site
    { host: "bad host", timezone: "Mars/Base", permalink_style: ":year", filter: "none" }.each do |name, value|
      assert_not Site.new(title: "x", host: "ok.example", name => value).valid?, name.to_s
    end
    assert site.valid?
  end

  test "a site with content can be deleted" do
    site = create_site
    article = create_article(site, create_user("ann", site:))
    create_comment(article)
    site.reload.destroy!
    assert_equal [ 0, 0, 0 ], [ Article.count, Comment.count, Event.count ]
  end

  test "articles are found by date in UTC and only within their site" do
    site = create_site(timezone: "Asia/Jakarta")
    article = create_article(site, create_user("ann", site:), published_at: Time.utc(2026, 1, 1, 20))
    assert_equal "/2026/1/1/hello-world", site.article_path(article)
    assert_equal article, site.find_article(year: "2026", month: "1", day: "1", permalink: "hello-world")
    assert_nil site.find_article(year: "2026", month: "13", day: "1", permalink: "hello-world")
    assert_nil create_site(host: "other.example").find_article(permalink: "hello-world")
  end
end
