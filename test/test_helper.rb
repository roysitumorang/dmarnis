ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module TestData
  PASSWORD = "correct horse"

  def create_site(host: "www.example.com", **attributes)
    Site.create!(title: "Test site", host:, filter: "markdown", **attributes)
  end

  def create_user(login, site: nil, admin: false, site_admin: false)
    user = User.create!(login:, email: "#{login}@example.com", password: PASSWORD, admin:, filter: "markdown")
    site&.memberships&.create!(user:, admin: site_admin)
    user
  end

  def create_article(site, user, title: "Hello world", section: site.home_section, **attributes)
    article = site.articles.create!({ user:, title:, body: "Some *body* text", filter: "markdown", published_at: 1.day.ago, comment_age: 30 }.merge(attributes))
    article.sections << section if section
    article
  end

  def create_comment(article, **attributes)
    article.comments.create!({ author: "Visitor", body: "Nice", author_ip: "127.0.0.1", approved: true }.merge(attributes))
  end

  def log_in(user, password: PASSWORD)
    post account_login_path, params: { login: user.login, password: }
  end
end

class ActiveSupport::TestCase
  include TestData
  parallelize(workers: 1)

  setup do
    # Ids can repeat between runs, so start every test without old theme files.
    FileUtils.rm_rf(Rails.configuration.x.themes_root)
    Rails.cache.clear
  end
end
