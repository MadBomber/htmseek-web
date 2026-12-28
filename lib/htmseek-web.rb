# frozen_string_literal: true

require_relative "htmseek/web"

Htmseek.register "htmseek-web", title: "Websites", role: "The pages of a website, by its sitemap or its links" do |plugin|
  plugin.source   Htmseek::Web::Source
  plugin.facets   *Htmseek::Web::FACETS
  plugin.settings Pathname(__dir__).join("../config/settings.yml").expand_path
end
