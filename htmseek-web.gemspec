# frozen_string_literal: true

require_relative "lib/htmseek/web/version"

Gem::Specification.new do |spec|
  spec.name        = "htmseek-web"
  spec.version     = Htmseek::Web::VERSION
  spec.authors     = [ "Dewayne VanHoozer" ]
  spec.summary     = "Websites as a source for HTMseek"
  spec.description = "A plugin for HTMseek, a Rails application on the HTM gem. It reads the pages of one website into a collection: " \
                     "found by the site's sitemap or else by following its links, within limits, as robots.txt allows, and as text without what is around it."
  spec.homepage    = "https://github.com/MadBomber/htmseek-web"
  spec.license     = "MIT"

  # As the application. HTMseek is an application and no gem, so it is no dependency here: README.md says which
  # state of it this version is built against.
  spec.required_ruby_version = ">= 4.1"

  spec.metadata = {
    "source_code_uri"       => spec.homepage,
    "changelog_uri"         => "#{spec.homepage}/blob/main/CHANGELOG.md",
    "rubygems_mfa_required" => "true",
    "allowed_push_host"     => "https://rubygems.org"
  }

  # test/ is in it: the application's own tests of a website in a collection use the made-up website of test/web_case.rb
  spec.files         = Dir.chdir(__dir__) { Dir.glob(%w[lib/**/*.rb config/**/*.yml test/**/*.rb docs/manual.md README.md CHANGELOG.md LICENSE]) }
  spec.require_paths = [ "lib" ]

  spec.add_dependency "nokogiri", ">= 1.18"
end
