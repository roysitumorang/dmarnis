require "test_helper"

class ArticleTest < ActiveSupport::TestCase
  setup do
    @site = create_site
    @user = create_user("ann", site: @site)
  end

  test "permalinks come from the title and stay unique" do
    assert_equal %w[cafe-au-lait cafe-au-lait-2], 2.times.map { create_article(@site, @user, title: "Café au lait!").permalink }
    assert_equal "article", create_article(@site, @user, title: "日本語").permalink
  end

  test "keeps the last five revisions and logs events" do
    article = create_article(@site, @user)
    6.times { |n| article.update!(body: "text #{n}", updater: @user) }
    assert_equal [ 7, 6, 5, 4, 3 ], article.versions.reload.map(&:version)
    assert_equal %w[edit publish], article.events.distinct.pluck(:mode).sort
    assert_no_difference(-> { article.versions.count }) do
      article.update!(comment_age: 0)
      article.skip_revision = true
      article.update!(body: "tiny fix")
    end
    assert_includes article.body_html, "tiny fix"
  end

  test "published, scheduled and draft" do
    assert_equal :published, create_article(@site, @user).status
    assert_equal :scheduled, create_article(@site, @user, published_at: 1.day.from_now).status
    assert_equal :draft, create_article(@site, @user, published_at: nil).status
    assert_equal 1, @site.articles.published.count
  end

  test "comment window" do
    assert create_article(@site, @user).accept_comments?
    assert_not create_article(@site, @user, published_at: 31.days.ago).accept_comments?
    assert create_article(@site, @user, published_at: 1.year.ago, comment_age: 0).accept_comments?
    assert_not create_article(@site, @user, comment_age: -1).accept_comments?
  end

  test "next and previous follow dates in blogs and position in pages" do
    old, new = [ 3, 1 ].map { |days| create_article(@site, @user, title: "Day #{days}", published_at: days.days.ago) }
    assert_equal new, old.next
    assert_equal old, new.previous
    assert_nil new.next

    pages = @site.sections.create!(name: "Pages", paged: true)
    first, second = %w[A B].map { |title| create_article(@site, @user, title:, section: pages) }
    pages.reorder_articles!([ second.id, first.id ])
    assert_equal first, second.next(pages)
    assert_nil second.previous(pages)
  end

  test "search matches words, title parts and treats wildcards literally" do
    article = create_article(@site, @user, title: "Postgres tuning", body: "Shared buffers matter")
    assert_equal [ article ], Article.search("buffers").to_a
    assert_equal [ article ], Article.search("tunin").to_a
    assert_empty Article.search("%")
    assert_empty Article.search("it's \"broken")
  end

  test "tags are parsed, shared and replaced" do
    article = create_article(@site, @user, tag_list: "Ruby, web apps")
    assert_equal [ "ruby", "web apps" ], article.reload.tags.map(&:name)
    article.update!(tag_list: 'ruby "big data"')
    assert_equal [ "big data", "ruby" ], article.reload.tags.map(&:name)
    assert_equal [ article ], Article.tagged_with("ruby").to_a
    assert_equal %w[a b c], Tag.parse("a b c")
  end
end
