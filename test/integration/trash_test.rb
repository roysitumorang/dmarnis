require "test_helper"

class TrashTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    @ann = create_user("ann", site: @site)
    @bob = create_user("bob", site: @site)
    @article = create_article(@site, @ann, title: "Findme", tag_list: "tea")
    @comment = create_comment(@article, body: "remark")
    @path = @site.article_path(@article)
    log_in @ann
  end

  test "an article in the trash disappears everywhere and comes back whole" do
    delete admin_article_path(@article)
    [ "/", "/tags/tea", "/search?q=findme", "/feed/atom.xml", "/feed/comments.xml", "/feed/all_comments.xml", "/sitemap.xml", "/archives",
      admin_root_path, admin_articles_path, admin_comments_path(filter: "all") ].each do |path|
      get path
      assert_response :success, path
      assert_no_match(/Findme|remark/, response.body.gsub(/value="[^"]*"/, "").gsub(/<p class="flash.*?<\/p>/m, ""), path)
    end
    [ @path, edit_admin_article_path(@article), admin_article_comments_path(@article) ].each { |path| get path; assert_response :not_found, path }
    post "#{@path}/comments", params: { comment: { author: "V", body: "x" } }
    assert_response :not_found

    get admin_trash_index_path
    assert_select "li", /Findme/
    patch admin_trash_path(@article)
    get @path
    assert_match "remark", response.body
  end

  test "a permalink can be reused, and restoring then picks another" do
    @article.trash!
    replacement = create_article(@site, @ann, title: "Findme")
    assert_equal "findme", replacement.permalink
    @article.reload.restore!
    assert_equal "findme-2", @article.permalink
  end

  test "members can only restore or erase their own articles" do
    @article.trash!
    log_in @bob
    patch admin_trash_path(@article)
    delete admin_trash_path(@article)
    assert @article.reload.trashed?
    log_in @ann
    delete admin_trash_path(@article)
    assert_not Article.exists?(@article.id)
    delete admin_trash_path(create_article(@site, @ann, title: "Alive"))
    assert_response :not_found
  end

  test "only old trash is purged" do
    @article.trash!
    travel(29.days) { Article.purge_trash }
    assert Article.exists?(@article.id)
    travel(31.days) { Article.purge_trash(@site) }
    assert_not Article.exists?(@article.id)
    assert_not Comment.exists?(@comment.id)
  end

  test "deleting a site also deletes its trash" do
    @article.trash!
    Site.find(@site.id).destroy!
    assert_equal [ 0, 0 ], [ Article.count, Tagging.count ]
  end
end
