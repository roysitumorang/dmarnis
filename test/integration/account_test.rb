require "test_helper"

class AccountTest < ActionDispatch::IntegrationTest
  include ActionMailer::TestHelper

  setup do
    @site = create_site
    @ann = create_user("ann", site: @site)
  end

  test "logging in and out" do
    api_get "/session"
    assert_response :unauthorized
    log_in @ann
    assert_response :created
    assert_match(/httponly/i, response.headers["Set-Cookie"].to_s)
    api_get "/session"
    assert_equal [ "ann", false, false ], [ json["user"]["login"], json["site_admin"], json["global_admin"] ]
    api_delete "/session"
    api_get "/admin/articles"
    assert_response :unauthorized
  end

  test "changes need the client header, so other websites can't make them" do
    log_in @ann
    article = create_article(@site, @ann)
    delete "/api/v1/admin/articles/#{article.id}"
    assert_response :forbidden
    post "/api/v1/session", params: { login: "ann", password: TestData::PASSWORD }
    assert_response :forbidden
    assert_not article.reload.trashed?
    assert_nil response.headers["Access-Control-Allow-Origin"]
  end

  test "wrong passwords, disabled users and members of other sites can't log in" do
    log_in @ann, password: "wrong"
    assert_response :unprocessable_content
    log_in create_user("out", site: create_site(host: "other.example"))
    assert_response :unprocessable_content
    api_post "/session", { login: { "a" => 1 }, password: [ 1 ] }
    assert_response :unprocessable_content
    @ann.disable!
    log_in @ann
    assert_response :unprocessable_content
  end

  test "losing membership ends access" do
    log_in @ann
    @ann.memberships.destroy_all
    api_get "/admin/overview"
    assert_response :unauthorized
  end

  test "resetting a password" do
    @ann.sessions.create!
    perform_enqueued_jobs { api_post "/password", { email: " ANN@example.com " } }
    url = URI(ActionMailer::Base.deliveries.last.body.to_s[%r{http://www\.example\.com\S+}])
    assert_equal "/account/password", url.path
    change = { token: Rack::Utils.parse_query(url.query)["token"], password: "a brand new one", password_confirmation: "a brand new one" }
    api_patch "/password", change
    assert_response :no_content
    assert_equal 0, @ann.sessions.count
    log_in @ann, password: "a brand new one"
    assert_response :created
    api_patch "/password", change
    assert_response :not_found
  end

  test "the reset link ignores a forged host, and unknown addresses get the same answer" do
    host! "evil.example"
    perform_enqueued_jobs { api_post "/password", { email: @ann.email } }
    assert_response :accepted
    assert_no_match "evil.example", ActionMailer::Base.deliveries.last.body.to_s
    assert_no_enqueued_emails { api_post "/password", { email: "who@example.com" } }
    assert_response :accepted
  end
end
