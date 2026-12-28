# frozen_string_literal: true

module Htmseek
  module Web
    # One website during one reading: its robots.txt, and its pages as far as that allows
    class Site
      # Bytes, and types. RFC 9309 asks for the first 500 kibibytes of the rules at least
      PAGE     = Want.new(largest: 5_000_000, types: %w[text/html application/xhtml+xml].freeze, cut: false)
      RULES    = Want.new(largest: 512_000, types: nil, cut: true)
      SITEMAP  = Want.new(largest: Sitemap::LARGEST, types: nil, cut: true)
      PATIENCE = 60    # seconds; a site that wants a longer wait is not read
      LONGEST  = 7_200 # seconds that one reading may spend on waiting

      # @return [String] its starting address
      attr_reader :start

      # @param start [String]
      # @param client [Client]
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
        wait = @client.pace.pause
        wait.positive? ? [ most, (LONGEST / wait).floor ].min : most
      end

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
          raise Unavailable, "#{Address.server(start)} asks for more than #{PATIENCE} seconds between requests. That is too slow to read it" if wait > PATIENCE

          @client.pace.at_least(wait)
        end
      end

      private

      def allow(address)
        raise Unsure, "#{address} is not below #{start}. If that is the site you mean, attach that address" unless below?(address)
        raise NoDocument, "The robots.txt of #{Address.server(start)} asks not to read #{address}" unless robots.allowed?(address)
      end

      # A robots.txt that is not there, or that nobody may see, allows everything
      def rules
        text = @client.get("https://#{Address.server(start)}/robots.txt", RULES).body
        text = Letters.up_to_last(text, /\n/) if text.bytesize == RULES.largest # half a rule would say something else
        Robots.new(text, agent: Client::AGENT)
      rescue Gone
        Robots.new("", agent: Client::AGENT)
      rescue Refused, Trouble, NoDocument => e
        raise Unavailable, e.message unless e.is_a?(Refused) && e.status&.start_with?("4")

        Robots.new("", agent: Client::AGENT)
      end
    end
  end
end
