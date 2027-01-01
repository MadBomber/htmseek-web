# frozen_string_literal: true

require "htmseek/http"
require_relative "web/version"

module Htmseek
  # The pages of a website: found by its sitemap, or else by following its links,
  # and read as text without what is around it
  module Web
    # Part of each stamp and note. Raise it when pages are read in another way, so that all are read again
    READER = "r3"

    # A page without text, or with hardly any. It may say "back soon"
    class Thin < Skip; end

    FACETS = [
      Facet.new(key: "site", label: "Site", type: :text, narrow: true),
      Facet.new(key: "authors", label: "Authors", type: :list, narrow: true, read: ->(document) { document.people.map(&:name) })
    ].freeze
  end
end

%w[address in_time tree tree/element tree/builder markdown hidden overview content places byline noted head links page sitemap_file sitemap site trail finds crawl source].each { require_relative "web/#{it}" }
