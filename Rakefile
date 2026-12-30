# frozen_string_literal: true

# HTMseek is an application and no gem, so the tests of this plugin run in a checkout of it, with its
# gems: HTMSEEK_APP names the folder, ../htmseek unless it is set. See README.md, "Tests".
#
#   HTMSEEK_APP=~/src/htmseek rake test

HERE = __dir__

# @param given [String, nil] the folder of the application, from here when it is relative
# @return [String] the folder, from the root
def application(given = ENV["HTMSEEK_APP"])
  folder = File.expand_path(given.to_s.empty? ? "../htmseek" : given, HERE)
  return folder if File.exist?(File.join(folder, "bin/rails"))

  abort "There is no HTMseek in #{folder}. Name a checkout of https://github.com/MadBomber/htmseek with HTMSEEK_APP."
end

# Runs a command of the application in its folder, with its gems and not with those of this folder
#
# @param command [Array<String>]
def in_application(*command)
  run = -> { sh(*command, chdir: application) }
  defined?(Bundler) ? Bundler.with_unbundled_env(&run) : run.call
end

desc "Run this plugin's own tests, in the application (HTMSEEK_APP). No database is needed"
task(:test) { in_application("bin/rails", "htmseek:test:plugin[#{HERE}]") }

namespace :test do
  desc "Run the application's tests with this folder as its only real plugin, and this plugin's own (needs the application's test database)"
  task(:set) { in_application("bin/rails", "htmseek:test:source[web,#{HERE}]") }
end

desc "Run the application's RuboCop on this folder"
task(:rubocop) { in_application("bin/rubocop", "--config", File.join(HERE, ".rubocop.yml"), HERE) }

task default: :test
