# frozen_string_literal: true

require "net/http"
require "openssl"
require "zlib"

module Htmseek
  module Web
    # Asks one web server, one address after the other, with a wait between them
    class Client
      AGENT    = "web-page-reader" # what robots.txt may call it
      HEADERS  = { "User-Agent" => "#{AGENT}/1.0", "Accept" => "text/html, application/xhtml+xml, application/xml;q=0.8" }.freeze
      HOPS     = 5 # redirects
      PATIENCE = 3 # troubles in a row, then the server counts as down

      # What says that the server cannot be reached now
      DOWN = [ SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, IOError, Net::ProtocolError, Net::HTTPBadResponse, Zlib::Error ].freeze

      # @return [Pace]
      attr_reader :pace

      # @param pause [Numeric] seconds between two requests
      # @param look_up [#call] gives the numbers of a server's name
      def initialize(pause:, look_up: Address.method(:look_up))
        @pace     = Pace.new(pause)
        @servers  = Servers.new(look_up)
        @troubles = 0
      end

      # @param address [String]
      # @param want [Want]
      # @yieldparam address [String] where a redirect leads, before it is asked; raise to stop
      # @return [Reply]
      # @raise [Htmseek::Gone] there is no such page
      # @raise [Htmseek::Unavailable] the server is down, or wants to be left alone
      # @raise [Refused, Trouble] this address cannot be read
      # @raise [NoDocument] it is no page of this site
      def get(address, want)
        (HOPS + 1).times do
          reply  = patiently(address) { ask(address, want) }
          onward = reply.onward
          return reply unless onward

          address = follow(address, onward)
          yield address if block_given?
        end
        raise Refused, "#{address} leads from one address to the next without end"
      end

      private

      # Counts the troubles that follow each other
      def patiently(address)
        yield.tap { @troubles = 0 }
      rescue Trouble, *DOWN => e
        @troubles += 1
        raise (@troubles < PATIENCE ? Trouble : Unavailable), "#{address} could not be read: #{e.message}"
      rescue Refused, Gone, NoDocument
        @troubles = 0
        raise
      end

      # @return [String] where the redirect leads
      def follow(address, onward)
        target = Address.tidy(onward, address)
        raise Refused, "#{address} leads to #{onward}, which is no web address" unless target
        unless Address.server(target) == Address.server(address)
          raise NoDocument, "#{address} leads to another server, #{target}. If that is the site you mean, attach that address"
        end

        target
      end

      # One request. Leaving the block early leaves the rest of the answer unread
      def ask(address, want)
        pace.wait
        uri  = URI.parse(address)
        http = @servers.connect(uri.host)
        http.request(Net::HTTP::Get.new(uri, HEADERS)) { |response| return want.take(address, response) }
      ensure
        http&.finish
        pace.answered
      end
    end
  end
end
