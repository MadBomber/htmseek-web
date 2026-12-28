# frozen_string_literal: true

module Htmseek
  module Web
    # One website during one reading: its robots.txt, and its pages as far as that allows
    class Site
      # Bytes, and types. RFC 9309 asks for the size of the rules, sitemaps.org for that of a sitemap
      PAGE     = Want.new(largest: 5_000_000, types: %w[text/html application/xhtml+xml].freeze)
      RULES    = Want.new(largest: 500_000, types: nil)
      SITEMAP  = Want.new(largest: 50_000_000, types: nil)
      PATIENCE = 60 # seconds; a site that wants a longer wait is not read

      # @return [String] its starting address
      attr_reader :start

      # @param start [String]
      # @param client [Client]
      def initialize(start, client)
        @start  = Address.tidy(start)
        @client = client
      end

      # @param address [String]
      # @return [Boolean] a page of this site that may be read
      def page?(address) = Address.server(address) == Address.server(start) && !Address.file?(address) && robots.allowed?(address)

      # @param address [String]
      # @return [Page]
      def page(address)
        allow(address)
        Page.new(@client.get(address, PAGE) { allow(it) })
      end

      # @return [String, nil] a sitemap's bytes, nil when there is none
      # @raise [Trouble] when it could not be asked for just now
      def sitemap(address)
        robots
        @client.get(address, SITEMAP).body
      rescue Gone, Refused, NoDocument
        nil
      end

      # Asked for once
      # @return [Robots]
      # @raise [Htmseek::Unavailable] without its rules a site is not read
      def robots
        @robots ||= rules.tap do |robots|
          wait = robots.delay
          raise Unavailable, "#{Address.server(start)} asks for #{wait.round} seconds between requests. That is too slow to read it" if wait > PATIENCE

          @client.pace.at_least(wait)
        end
      end

      private

      def allow(address)
        raise NoDocument, "The robots.txt of #{Address.server(start)} asks not to read #{address}" unless robots.allowed?(address)
      end

      # A robots.txt that is not there, or that nobody may see, allows everything
      def rules
        Robots.new(@client.get("https://#{Address.server(start)}/robots.txt", RULES).body, agent: Client::AGENT)
      rescue Gone
        Robots.new("", agent: Client::AGENT)
      rescue Refused, Trouble, NoDocument => e
        raise Unavailable, e.message unless e.is_a?(Refused) && e.status&.start_with?("4")

        Robots.new("", agent: Client::AGENT)
      end
    end
  end
end
