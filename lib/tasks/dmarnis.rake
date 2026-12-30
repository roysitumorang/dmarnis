namespace :dmarnis do
  desc "Empty old trash and other leftovers now instead of tonight"
  task(purge: :environment) { PurgeJob.perform_now }

  desc "Show what background jobs are doing"
  task jobs: :environment do
    puts "waiting #{SolidQueue::ReadyExecution.count}, scheduled #{SolidQueue::ScheduledExecution.count}, " \
         "running #{SolidQueue::ClaimedExecution.count}, failed #{SolidQueue::FailedExecution.count}"
    puts "No job runner is active. Start the web server, or bin/jobs." if SolidQueue::Process.where(kind: "Worker").none?
    SolidQueue::FailedExecution.includes(:job).order(created_at: :desc).limit(20).each do |failure|
      puts "#{failure.created_at.iso8601} #{failure.job.class_name}: #{failure.message.to_s.truncate(150)}"
    end
  end

  desc "Try failed background jobs again"
  task retry_failed: :environment do
    jobs = SolidQueue::Job.where(id: SolidQueue::FailedExecution.select(:job_id)).to_a
    SolidQueue::FailedExecution.retry_all(jobs)
    puts "#{jobs.size} put back in the queue."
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
