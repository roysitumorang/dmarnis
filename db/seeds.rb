Rails.application.load_tasks if Rake::Task.tasks.empty?
Rake::Task["dmarnis:setup"].invoke unless Site.kept.exists?
