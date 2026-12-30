require "test_helper"

class MovedArticleTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    @ann = create_user("ann", site: @site)
    @article = create_article(@site, @ann, title: "First name")
    @old = @site.article_path(@article)
  end

  test "the old address and everything below it redirect" do
    comment = create_comment(@article)
    @article.update!(permalink: "second")
    new = @site.article_path(@article)
    { "" => "", "/comments.xml" => "/comments.xml", "/comments/#{comment.id}" => "/comments/#{comment.id}" }.each do |from, to|
      get "#{@old}#{from}"
      assert_redirected_to "http://www.example.com#{new}#{to}"
    end
    get "#{@old}/a/b/c"
    assert_response :not_found
  end

  test "moving again leaves no chain, and moving back leaves no loop" do
    @article.update!(permalink: "second")
    second = @site.article_path(@article)
    @article.update!(permalink: "third")
    third = @site.article_path(@article)
    [ @old, second ].each { |path| get path; assert_redirected_to "http://www.example.com#{third}" }

    @article.update!(permalink: "first-name")
    get @old
    assert_response :success
    [ second, third ].each { |path| get path; assert_redirected_to "http://www.example.com#{@old}" }
  end

  test "a changed date redirects, drafts don't" do
    @article.update!(published_at: 3.days.ago)
    get @old
    assert_redirected_to "http://www.example.com#{@site.article_path(@article)}"
    draft = create_article(@site, @ann, title: "Draft", published_at: nil)
    assert_no_difference(-> { Redirect.count }) { draft.update!(permalink: "other", published_at: Time.current) }
  end

  test "a new article takes over an address" do
    @article.update!(permalink: "second")
    fresh = create_article(@site, @ann, title: "First name", published_at: @article.published_at)
    assert_equal @old, @site.article_path(fresh)
    get @old
    assert_response :success
  end

  test "pages in a section redirect too" do
    pages = @site.sections.create!(name: "About", paged: true)
    create_article(@site, @ann, title: "Front", section: pages)
    page = create_article(@site, @ann, title: "Team", section: pages)
    page.update!(permalink: "people")
    get "/about/team"
    assert_redirected_to "http://www.example.com/about/people"
  end

  test "manual redirects win over automatic ones" do
    @site.redirects.create!(source: @old, target: "/chosen")
    @article.update!(permalink: "second")
    get @old
    assert_redirected_to "http://www.example.com/chosen"
  end
end
