require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

# Load .env if present without extra gems
[File.expand_path("../.env", __dir__), File.expand_path("../../.env", __dir__)].each do |env_file|
  if File.exist?(env_file)
    File.foreach(env_file) do |line|
      line = line.strip
      next if line.empty? || line.start_with?("#") || !line.include?("=")
      key, val = line.split("=", 2)
      ENV[key.strip] ||= val.to_s.strip.gsub(/\A["']|["']\Z/, "")
    end
  end
end

module Backend
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 7.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w(assets tasks))

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")

    # Only loads a smaller set of middleware suitable for API only apps.
    # Middleware like session, flash, cookies can be added back manually.
    # Skip views, helpers and assets when generating a new resource.
    config.api_only = true

    # Avoid dumping Supabase internal schemas (auth, storage, vault, etc.) into schema.rb
    config.active_record.dump_schemas = "public"
  end
end
