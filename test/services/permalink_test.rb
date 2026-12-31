require "test_helper"

class PermalinkTest < ActiveSupport::TestCase
  ID = "01941f29-7c00-7000-8000-000000000005"

  test "recognizes an article with and without a suffix" do
    permalink = Permalink.new(":year/:month/:day/:permalink")
    params = { year: "2006", month: "9", day: "1", permalink: "foo" }
    assert_equal params, permalink.recognize("2006/9/1/foo").params
    assert_equal "comments", permalink.recognize("2006/9/1/foo/comments").suffix
    assert_equal ID, permalink.recognize("2006/9/1/foo/comments/#{ID}").comment_id
    assert_equal "changes.xml", permalink.recognize("2006/9/1/foo/changes.xml").suffix
    [ "200/9/1/foo", "2006/239/1/foo", "2006/9/1/foo/bar", "2006/9/1/foo/comment", "2006/9/1/foo/comments/5", "2006/9/1/foo\nx" ].each do |bad|
      assert_nil permalink.recognize(bad), bad
    end
  end

  test "literal parts are escaped" do
    assert_nil Permalink.new("a.b/:id").recognize("axb/#{ID}")
    assert_equal({ id: ID }, Permalink.new("a.b/:id").recognize("a.b/#{ID}").params)
    assert_nil Permalink.new("a.b/:id").recognize("a.b/1")
  end

  test "rejects styles that can't identify an article" do
    assert_empty Permalink.new("articles/:id").errors
    [ ":year/:month", ":month/:permalink", "a//:id", ":id/:foo", ":id/:id", ":year/:day/:id" ].each do |style|
      assert_not_empty Permalink.new(style).errors, style
    end
  end
end
