require_relative 'boot'

require 'rails/all'

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Cairn
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # libvips (used in the Docker image) when it can be loaded, otherwise ImageMagick.
    # Force one with CAIRN_IMAGE_PROCESSOR=vips or mini_magick.
    config.active_storage.variant_processor =
      if ENV['CAIRN_IMAGE_PROCESSOR'].present?
        ENV['CAIRN_IMAGE_PROCESSOR'].to_sym
      else
        begin
          require 'vips'
          :vips
        rescue LoadError
          :mini_magick
        end
      end
    config.time_zone = 'Europe/Istanbul'
    config.i18n.available_locales = %i[en tr]
    config.i18n.default_locale = :en
    config.i18n.fallbacks = [ :en ]

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
