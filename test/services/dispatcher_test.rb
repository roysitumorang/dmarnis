require "test_helper"

class DispatcherTest < ActiveSupport::TestCase
  PARAMS = { year: "2006", month: "9", day: "1", permalink: "foo" }.freeze
  COMMENT_ID = "01941f29-7c00-7000-8000-000000000005"

  setup do
    @site = create_site
    @home = @site.home_section
    @about = @site.sections.create!(name: "About", path: "about", paged: true)
    @europe = @site.sections.create!(name: "Europe", path: "earth/europe")
    @site.reload
  end

  test "sections" do
    assert_dispatch :list, @home, ""
    assert_dispatch :list, @europe, "earth/europe"
    assert_dispatch :page, @about, "about"
    assert_dispatch :page, @about, "about/foo", "foo"
    assert_dispatch :error, @about, "about/foo/bar"
    assert_dispatch :error, @home, "foo"
    assert_dispatch :error, nil, "foo//bar"
  end

  test "archives" do
    assert_dispatch :archives, @home, "archives"
    assert_dispatch :archives, @home, "archives/2006/9", "2006", "9"
    assert_dispatch :archives, @europe, "earth/europe/archives/2006", "2006"
    %w[archives/foo archives/2006/foo archives/2006/13 archives/2006/9/foo].each { |path| assert_dispatch :error, @home, path }
  end

  test "tags and search" do
    assert_dispatch :tags, nil, "tags"
    assert_dispatch :tags, nil, "tags/a/b", "a", "b"
    assert_dispatch :search, nil, "search"
    assert_dispatch :error, nil, "search/foo"
  end

  test "articles, comments and their feeds" do
    assert_dispatch :single, nil, "2006/9/1/foo", PARAMS
    assert_dispatch :comments, nil, "2006/9/1/foo/comments", PARAMS
    assert_dispatch :comment, nil, "2006/9/1/foo/comments/#{COMMENT_ID}", PARAMS, COMMENT_ID
    assert_dispatch :comments_feed, nil, "2006/9/1/foo/comments.xml", PARAMS
    assert_dispatch :changes_feed, nil, "2006/9/1/foo/changes.xml", PARAMS
  end

  test "redirects" do
    @site.redirects.create!(source: "deny/*")
    @site.redirects.create!(source: "from/here", target: "/to/here")
    @site.redirects.create!(source: "wild/*", target: "/this/$1")
    @site.redirects.create!(source: "vars/?/*", target: "/this/$2/$1")
    assert_dispatch :error, nil, "deny/foo/bar"
    assert_dispatch :redirect, nil, "from/here", "/to/here"
    assert_dispatch :redirect, nil, "wild/foo/bar", "/this/foo/bar"
    assert_dispatch :redirect, nil, "vars/foo/bar/baz", "/this/bar/baz/foo"
  end

  test "a wildcard can't redirect to another host" do
    @site.redirects.create!(source: "go*", target: "/$1")
    assert_equal "/evil.example", Dispatcher.call(@site, "go/evil.example").args.first
    assert_not @site.redirects.new(source: "x", target: "//evil.example").valid?
    assert_not @site.redirects.new(source: "x", target: "javascript:alert(1)").valid?
  end

  private

  def assert_dispatch(action, section, path, *args)
    result = Dispatcher.call(@site, path)
    assert_equal action, result.action, path
    section ? assert_equal(section, result.section, path) : assert_nil(result.section, path)
    assert_equal args, result.args, path unless action == :error
  end
end
