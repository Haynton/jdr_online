require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module JdrOnline
  class Application < Rails::Application
    config.generators do |generate|
      generate.assets false
      generate.helper false
      generate.test_framework :test_unit, fixture: false
    end
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    config.i18n.available_locales = %i[fr en]
    # English is the fallback because it is the most widely understood language
    config.i18n.default_locale = :en

    # The error pages are pages of the app (ErrorsController), translated and drawn like the rest, not public/*.html
    config.exceptions_app = routes

    # The sender of every email (Devise and the mailers of the app): written once, read by both
    config.x.mail_sender = "Fumble Quest <noreply@fumblequest.com>"

    # The pages leave compressed (the room of the game master: 3 MB, 184 KB once compressed). After the static files,
    # which Sprockets compresses beforehand
    config.middleware.insert_after ActionDispatch::Static, Rack::Deflater
  end
end
