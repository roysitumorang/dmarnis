require "test_helper"

class AccountTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @site = create_site
    @ann = create_user("ann", site: @site)
  end

  test "logging in returns to the page that asked for it" do
    get admin_articles_path
    assert_redirected_to account_login_path
    log_in @ann
    assert_redirected_to admin_articles_path
    get admin_articles_path
    assert_response :success
    delete account_logout_path
    get admin_articles_path
    assert_redirected_to account_login_path
  end

  test "wrong passwords, disabled users and members of other sites can't log in" do
    log_in @ann, password: "wrong"
    assert_response :unprocessable_content
    outsider = create_user("out", site: create_site(host: "other.example"))
    log_in outsider
    assert_response :unprocessable_content
    @ann.disable!
    log_in @ann
    assert_response :unprocessable_content
  end

  test "disabling a user or removing them ends their session" do
    log_in @ann
    @ann.memberships.destroy_all
    get admin_root_path
    assert_redirected_to account_login_path
  end

  test "resetting a password" do
    @ann.sessions.create!
    perform_enqueued_jobs { post account_password_path, params: { email: " ANN@example.com " } }
    url = ActionMailer::Base.deliveries.last.body.to_s[%r{http://www\.example\.com\S+}]
    get url
    assert_response :success
    token = Rack::Utils.parse_query(URI(url).query)["token"]
    patch account_password_path, params: { token:, password: "a brand new one", password_confirmation: "a brand new one" }
    assert_redirected_to account_login_path
    assert_equal 0, @ann.sessions.count
    log_in @ann, password: "a brand new one"
    assert_redirected_to admin_root_path
    get edit_account_password_path(token:)
    assert_redirected_to new_account_password_path
  end

  test "the reset link ignores a forged host, and unknown addresses get the same answer" do
    host! "evil.example"
    perform_enqueued_jobs { post account_password_path, params: { email: @ann.email } }
    assert_no_match "evil.example", ActionMailer::Base.deliveries.last.body.to_s
    answer = flash[:notice]
    assert_no_enqueued_emails { post account_password_path, params: { email: "who@example.com" } }
    assert_equal answer, flash[:notice]
  end
end
