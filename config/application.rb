require_relative "boot"

require "rails"
require "active_model/railtie"
require "active_job/railtie"
require "active_record/railtie"
require "active_storage/engine"
require "action_controller/railtie"
require "action_mailer/railtie"
require "action_view/railtie"
require "rails/test_unit/railtie"

Bundler.require(*Rails.groups)

module Dmarnis
  class Application < Rails::Application
    config.load_defaults 8.1
    config.autoload_lib(ignore: %w[assets tasks])

    config.api_only = true
    # Logging in uses a cookie, which API-only apps leave out.
    config.middleware.use ActionDispatch::Cookies
    config.action_controller.wrap_parameters_by_default = false

    config.x.mail_from = ENV.fetch("MAIL_FROM", "dmarnis@localhost")

    # Triggers and functions only fit in db/structure.sql, not in schema.rb.
    config.active_record.schema_format = :sql

    # Jobs are kept in PostgreSQL. Finished ones are cleared after a day.
    config.active_job.queue_adapter = :solid_queue
    config.solid_queue.clear_finished_jobs_after = 1.day
    config.action_mailer.delivery_job = "MailJob"

    config.active_storage.variant_processor = :vips
    config.generators.system_tests = nil
    config.generators { |generators| generators.orm :active_record, primary_key_type: :uuid }
  end
end
