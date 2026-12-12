source "https://rubygems.org"

# Heroku reads the Ruby version here (written in Gemfile.lock): without it, it picks its own
ruby file: ".ruby-version"

# config base gem
gem "rails", "~> 8.1.3", ">= 8.1.3.1"
gem "pg", "~> 1.1"
gem "puma", ">= 5.0"
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"
gem "jbuilder"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
# gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[windows jruby]

# Use the database-backed adapters for Rails.cache, Active Job, and Action Cable
gem "solid_cache"
gem "solid_queue"
gem "solid_cable"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem "kamal", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
gem "image_processing", "~> 1.2"
# The images of the maps of the tables, stored by Cloudinary in production (Active Storage service cloudinary)
gem "cloudinary", "~> 2.4"
# Signs the tokens that let a person of a table into its video call (LiveKit), and the calls of the server to LiveKit
gem "jwt", "~> 3.4"

gem "sprockets-rails"
gem "tailwindcss-rails", "~> 4.7"
gem "devise"
gem "devise-i18n", "~> 1.16"
gem "rails-i18n", "~> 8.1"
gem "simple_form", github: "heartcombo/simple_form"

group :development, :test do
  gem "dotenv-rails"
  gem "debug", platforms: %i[mri windows], require: "debug/prelude"
  gem "bundler-audit", require: false
  gem "brakeman", require: false
  gem "rubocop-rails-omakase", require: false
end

group :development do
  gem "web-console"
end

group :test do
  gem "capybara"
  gem "selenium-webdriver"
end
