# frozen_string_literal: true

module Htmseek
  module Web
    # One website during one reading: its robots.txt, and its pages as far as that allows
    class Site
      PAGE    = Http::Want.new(largest: 5_000_000, types: %w[text/html application/xhtml+xml].freeze, robots: true)
      SITEMAP = Http::Want.new(largest: Sitemap::LARGEST, cut: true)
      LONGEST = 7_200 # seconds that one reading may spend on waiting

      # @return [String] its starting address
      attr_reader :start

      # @param start [String]
      # @param client [Http::Client]
      def initialize(start, client)
        @start  = Address.tidy(start)
        @folder = Address.folder(@start)
        @client = client
      end

      # @param address [String]
      # @return [Boolean] a page of this site, below its starting address, that may be read
      def page?(address) = below?(address) && !Address.file?(address) && robots.allowed?(address)

      # @param address [String]
      # @return [Boolean] whether it is the starting address or below it
      def below?(address)
        path = Address.path(address)
        Address.server(address) == Address.server(start) && (path == @folder || path.start_with?("#{@folder}/"))
      end

      # @param most [Integer] pages that somebody wants to look at in one reading
      # @return [Integer] no more than can be waited for
      def at_most(most)
        robots
        wait = @client.pace(start).pause
        wait.positive? ? [ most, (LONGEST / wait).floor ].min : most
      end

      # @param address [String]
      # @param note [Object, nil] of the page as it was read before
      # @return [Page, :unchanged]
      def page(address, note: nil)
        allow(address)
        reply = @client.get(address, PAGE, note:) { allow(it) }
        reply == UNCHANGED ? reply : Page.new(reply)
      end

      # @return [String, nil] a sitemap's bytes, nil when there is none
      # @raise [Http::Trouble] when it could not be asked for just now
      def sitemap(address)
        robots
        @client.get(address, SITEMAP).body
      rescue Gone, Skip, Http::Refused
        nil
      end

      # @return [Http::Robots]
      # @raise [Htmseek::Unavailable] without its rules a site is not read
      def robots = @client.robots(start)

      private

      def allow(address)
        raise Http::Elsewhere, "#{Http::Address.shown(address)} is not below #{Http::Address.shown(start)}. If that is the site you mean, attach that address" unless below?(address)
      end
    end
  end
end
