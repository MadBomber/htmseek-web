# frozen_string_literal: true

require "digest"

module Htmseek
  module Web
    # Finds the pages of a site by following its links from the starting address,
    # the nearest first. Each page has to be read for that, so its document comes along
    class Crawl
      # @return [Hash{String => StandardError}] pages that could not be read, and why
      attr_reader :failures

      # @param site [Site]
      # @param depth [Integer] links away from the start
      def initialize(site, depth:)
        @site     = site
        @trail    = Trail.new(site.start, depth)
        @failures = {}
        @entries  = []
      end

      # @param most [Integer] pages to ask for
      # @return [Htmseek::Listing]
      # @raise [Htmseek::Unavailable] when the starting address cannot be read
      def listing(most:)
        most.times do
          address, distance = @trail.next
          break unless address

          visit(address, distance)
        end
        Listing.new(entries: @entries.uniq(&:key), complete: @trail.walked? && failures.empty?)
      end

      private

      def visit(address, distance)
        page = @site.page(address)
        key  = key_of(address, page.names)
        [ page.address, key ].compact.each { @trail.see(it) }
        @trail.add(page.links.select { @site.page?(it) }, distance + 1)
        keep(page, key) if key
      rescue Refused, Trouble, Gone, NoDocument => e
        raise Unavailable, e.message if distance.zero?

        fail_at(address, e) unless e.is_a?(NoDocument)
      end

      # @param asked [String]
      # @param names [Array<String>] addresses of the page, the best first
      # @return [String, nil] the one to list it under; nil when that one is, or will be, listed by itself
      def key_of(asked, names)
        key = names.find { @site.page?(it) }
        key if [ asked ].include?(key) || !@trail.seen?(key)
      end

      def keep(page, key)
        document = page.document
        @entries << Entry.new(key:, stamp: Digest::SHA256.hexdigest(document.to_h.inspect), document:)
      rescue NoDocument
        nil # its links are followed, and that is all
      end

      # A page that is gone may be one that was read before. One that cannot be read
      # is listed all the same, so that the reading can say why
      def fail_at(address, error)
        gone = error.is_a?(Gone)
        failures[address] = error unless gone
        @entries << Entry.new(key: address, gone:)
      end
    end
  end
end
