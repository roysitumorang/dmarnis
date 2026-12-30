namespace :dmarnis do
  desc "Delete articles trashed over 30 days ago and old unsaved copies (also happens when an admin opens the overview)"
  task purge: :environment do
    Article.purge_trash
    Autosave.purge_expired
  end

  desc "Rebuild the stored HTML of every article, e.g. to give older pictures smaller sizes"
  task rerender: :environment do
    Article.find_each(&:rerender!)
    Site.find_each(&:touch)
  end

  desc "Create the first site and administrator (SITE_HOST, SITE_TITLE, ADMIN_LOGIN, ADMIN_EMAIL, ADMIN_PASSWORD)"
  task setup: :environment do
    abort "A site already exists. Add more under Admin > Sites." if Site.exists?

    password = ENV["ADMIN_PASSWORD"].presence || SecureRandom.alphanumeric(16)
    ActiveRecord::Base.transaction do
      site = Site.create!(title: ENV.fetch("SITE_TITLE", "My site"), host: ENV.fetch("SITE_HOST", "localhost"))
      user = User.create!(login: ENV.fetch("ADMIN_LOGIN", "admin"), email: ENV.fetch("ADMIN_EMAIL", "admin@example.com"), password:, admin: true)
      article = site.articles.create!(user:, title: "Welcome to Dmarnis", published_at: Time.current, comment_age: site.comment_age,
                                      body: "This is your first article. Log in at @/admin@ to edit or delete it, then start writing.")
      article.sections << site.home_section
      puts "Created #{site.title} at #{site.host}"
      puts "Log in at /admin as #{user.login}#{" with password #{password}" if ENV['ADMIN_PASSWORD'].blank?}"
    end
  end
end
