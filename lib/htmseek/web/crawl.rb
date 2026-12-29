# frozen_string_literal: true

module Htmseek
  module Web
    # Finds the pages of a site by following its links from the starting address,
    # the nearest first. Each page has to be read for that, so its document comes along
    class Crawl
      # @param site [Site]
      # @param depth [Integer] links away from the start
      # @param least [Integer] letters that a page must have
      # @param seconds [Numeric] then no further page is asked for, and the listing is not complete
      def initialize(site, depth:, least:, seconds: Float::INFINITY)
        @site  = site
        @until = Http::Pace.now + seconds
        @trail = Trail.new(site.start, depth)
        @finds = Finds.new(least)
        @known = Hash.new { |known, address| known[address] = site.page?(address) } # the same links are on every page
      end

      # @return [Hash{String => StandardError}] pages that brought no document, and why
      def failures = @finds.failures

      # @param most [Integer] pages to ask for
      # @return [Htmseek::Listing]
      # @raise [Htmseek::Unavailable] when the starting address cannot be read
      def listing(most:)
        most.times do
          address, distance = @trail.next
          break unless address

          visit(address, distance)
          break @trail.break_off if Http::Pace.now >= @until
        end
        @finds.listing(@trail.walked?)
      end

      private

      # One page may be odd in ways that nobody thought of. That is no reason to lose the others
      def visit(address, distance)
        page = @site.page(address)
        arrive(address, page)
        @trail.add(readable(address, [ page.other ].compact), distance)
        @trail.add(readable(address, page.links), distance + 1)
        @trail.break_off if page.more_links?
      rescue Unavailable
        raise
      rescue StandardError => e
        raise Unavailable, e.message if address == @site.start

        miss(address, e)
      end

      # A page that did not come may be the only one that leads to others
      def miss(address, error)
        @finds.miss(address, error)
        @trail.break_off unless error.is_a?(Skip) || error.is_a?(Gone)
      end

      # @param address [String] what was asked for. The page may have come from another one
      def arrive(address, page)
        found = page.address
        miss(address, Http::Elsewhere.new("#{Http::Address.shown(address)} leads to #{Http::Address.shown(found)} for now")) unless page.lasting?
        @finds.keep(page) if found == address || !@trail.seen?(found)
        @trail.see(found)
      end

      # @param address [String] of the page that these are on
      def readable(address, links) = InTime.call(address) { links.select { @known[it] } }
    end
  end
end
