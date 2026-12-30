require "test_helper"

class AutosaveTest < ActionDispatch::IntegrationTest
  setup do
    @site = create_site
    @ann = create_user("ann", site: @site)
    @bob = create_user("bob", site: @site)
    @article = create_article(@site, @ann, title: "Public title")
    log_in @ann
    @id = SecureRandom.uuid_v7
  end

  test "an unsaved copy leaves the article alone, can be opened, and is cleared by saving" do
    keep(@id, @article, title: "Better title", section_ids: [ "" ])
    assert_response :no_content
    assert_equal "Public title", @article.reload.title

    get edit_admin_article_path(@article)
    assert_select ".flash", /Better title/
    assert_select "input[name='article[title]'][value='Public title']"
    get edit_admin_article_path(@article, autosave: @id)
    assert_select "input[name='article[title]'][value='Better title']"
    assert_select "input[name=autosave_id][value='#{@id}']"
    assert_select "input[name='article[section_ids][]'][checked]", 0

    patch admin_article_path(@article), params: { autosave_id: @id, article: { title: "" } }
    assert Autosave.exists?(@id)
    assert_select "input[name=autosave_id][value='#{@id}']"
    patch admin_article_path(@article), params: { autosave_id: @id, article: { title: "Better title" } }
    assert_not Autosave.exists?(@id)
  end

  test "new articles keep one copy per tab" do
    other = SecureRandom.uuid_v7
    keep(@id, nil, title: "One")
    keep(other, nil, title: "Two")
    keep(other, nil, title: "Two again")
    get new_admin_article_path
    assert_select ".flash", 2
    delete admin_autosave_path(other)
    assert_equal [ "One" ], Autosave.all.map(&:title)
  end

  test "copies are private and ids can't be taken over" do
    keep(@id, @article, title: "Mine")
    log_in @bob
    keep(@id, @article, title: "Stolen")
    assert_response :not_found
    assert_equal "Mine", Autosave.find(@id).title
    get edit_admin_article_path(@article)
    assert_no_match "Mine", response.body
    get edit_admin_article_path(@article, autosave: @id)
    assert_response :not_found
    delete admin_autosave_path(@id)
    assert_response :not_found
    patch admin_article_path(@article), params: { autosave_id: @id, article: { title: "Bob's" } }
    assert Autosave.exists?(@id)
  end

  test "bad ids, other sites and oversized copies are refused" do
    keep("nonsense", nil, title: "x")
    assert_response :not_found
    keep(@id, create_article(create_site(host: "other.example"), @ann), title: "x")
    assert_response :not_found
    keep(@id, nil, body: "x" * (Autosave::MAX_BYTES + 1))
    assert_response :content_too_large
    assert_equal 0, Autosave.count
  end

  private

  def keep(id, article, **fields)
    put admin_autosave_path(id), params: { article_id: article&.id, article: fields }
  end
end
