# frozen_string_literal: true

module Htmseek
  # The pages of a website: found by its sitemap, or else by following its links,
  # and read as text without what is around it
  module Web
    # This one address cannot be read. Others may be
    class Refused < StandardError
      # @return [String, nil] what the server answered, such as "403"
      attr_reader :status

      def initialize(message = nil, status: nil)
        super(message)
        @status = status
      end
    end

    # The server did not answer, or not well. Once, it is this address's matter;
    # several times in a row, the server is down
    class Trouble < StandardError; end

    # Nothing can be kept of this address now, but that may be another matter tomorrow:
    # it leads to another site, or has hardly any text. So nothing follows from it
    class Unsure < Refused; end

    # Nothing is wrong, but there is nothing to keep: a list of links, a picture,
    # or a page that is not to be read or indexed
    class NoDocument < StandardError; end

    FACETS = [
      Facet.new(key: "site", label: "Site", type: :text, narrow: true),
      Facet.new(key: "author", label: "Author", type: :list, narrow: true, read: ->(document) { document.people.map(&:name) })
    ].freeze
  end
end

require_relative "web/address"
require_relative "web/robots"
require_relative "web/pace"
require_relative "web/want"
require_relative "web/servers"
require_relative "web/client"
require_relative "web/letters"
require_relative "web/markdown"
require_relative "web/content"
require_relative "web/byline"
require_relative "web/page"
require_relative "web/sitemap"
require_relative "web/site"
require_relative "web/trail"
require_relative "web/finds"
require_relative "web/crawl"
require_relative "web/source"
