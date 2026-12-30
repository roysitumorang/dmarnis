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

    # Each site gets its own copy of its themes under here.
    config.x.themes_root = ENV.fetch("THEMES_ROOT") { Rails.root.join("storage/themes").to_s }
    config.x.mail_from = ENV.fetch("MAIL_FROM", "dmarnis@localhost")

    config.active_storage.variant_processor = :vips
    config.generators.system_tests = nil
    config.generators { |generators| generators.orm :active_record, primary_key_type: :uuid }
  end
end
