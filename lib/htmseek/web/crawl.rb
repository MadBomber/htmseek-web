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
      # @param most [Integer] pages to ask for
      def initialize(site, depth:, most:)
        @site     = site
        @depth    = depth
        @most     = most
        @failures = {}
        @entries  = []
        @waiting  = [ [ site.start, 0 ] ]
        @seen     = { site.start => true }
        @complete = true
      end

      # @return [Htmseek::Listing]
      # @raise [Htmseek::Unavailable] when the starting address cannot be read
      def listing
        asked = 0
        while (address, depth = @waiting.shift)
          break @complete = false if asked >= @most

          asked += 1
          visit(address, depth)
        end
        Listing.new(entries: @entries.uniq(&:key), complete: @complete)
      end

      private

      def visit(address, depth)
        page = @site.page(address)
        key  = own_address(page, address)
        @seen[page.address] = true
        go_on(page.links, depth + 1)
        keep(page, key) if key
      rescue Refused, Trouble, Gone => e
        fail_at(address, depth, e)
      end

      # @return [String, nil] the name of the page; nil when it is, or will be, listed under another address
      def own_address(page, asked)
        return if page.address != asked && @seen[page.address]

        own = page.canonical
        return page.address if own.nil? || [ page.address, asked ].include?(own) || !@site.page?(own)
        return if @seen[own]

        @seen[own] = true
        own
      end

      def go_on(addresses, depth)
        fresh = addresses.select { !@seen[it] && @site.page?(it) }
        return if fresh.empty?
        return @complete = false if depth > @depth

        fresh.each { @seen[it] = true }
        @waiting.concat(fresh.map { [ it, depth ] })
      end

      def keep(page, key)
        document = page.document
        @entries << Entry.new(key:, stamp: Digest::SHA256.hexdigest(document.to_h.inspect), document:)
      rescue NoDocument
        nil # its links are followed, and that is all
      end

      # A page that is gone may be one that was read before. One that cannot be read
      # is listed all the same, so that the reading can say why
      def fail_at(address, depth, error)
        raise Unavailable, error.message if depth.zero?
        return @entries << Entry.new(key: address, gone: true) if error.is_a?(Gone)

        @complete = false
        @failures[address] = error
        @entries << Entry.new(key: address)
      end
    end
  end
end
