# frozen_string_literal: true

require "net/http"
require "openssl"

module Htmseek
  module Web
    # Asks one web server, one address after the other, with a wait between them.
    # Says in the core's words, or in the plugin's, what went wrong
    class Client
      AGENT    = "web-page-reader" # what robots.txt may call it
      HEADERS  = { "User-Agent" => "#{AGENT}/1.0", "Accept" => "text/html, application/xhtml+xml, application/xml;q=0.8" }.freeze
      TIMEOUT  = 20  # seconds to connect, and to wait for more
      LONGEST  = 60  # seconds for one answer
      HOPS     = 5   # redirects
      PATIENCE = 3   # troubles in a row, then the server counts as down

      # What says that the server cannot be reached now
      DOWN = [ SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, IOError, Net::ProtocolError, Net::HTTPBadResponse, Zlib::Error ].freeze

      # An answer. `address` is where it came from in the end
      Reply = Data.define(:address, :headers, :body) do
        # @return [String] such as "text/html"
        def type = headers.fetch("content-type", "").split(";").first.to_s.strip.downcase

        # @return [String, nil]
        def charset = headers.fetch("content-type", "")[/charset\s*=\s*"?([^\s";]+)/i, 1]
      end

      # @return [Float] seconds between two requests
      attr_accessor :pause

      # @param pause [Numeric]
      # @param look_up [#call] gives the numbers of a server's name
      def initialize(pause:, look_up: Address.method(:look_up))
        @pause    = pause
        @look_up  = look_up
        @numbers  = {}
        @troubles = 0
      end

      # @param address [String]
      # @param largest [Integer] bytes
      # @param types [Array<String>, nil] kinds of content that are wanted; nil is any
      # @yieldparam address [String] where a redirect leads, before it is asked; raise to stop
      # @return [Reply]
      # @raise [Htmseek::Gone] there is no such page
      # @raise [Htmseek::Unavailable] the server is down, or wants to be left alone
      # @raise [Refused, Trouble] this address cannot be read
      def get(address, largest:, types: nil, &)
        (HOPS + 1).times do
          reply = patiently(address) { ask(address, largest:, types:) }
          return reply unless (to = reply.headers["location"])

          address = follow(address, to, &)
        end
        raise Refused, "#{address} leads from one address to the next without end"
      end

      private

      # Counts the troubles that follow each other
      def patiently(address)
        yield.tap { @troubles = 0 }
      rescue Trouble, *DOWN => e
        @troubles += 1
        message = "#{address} could not be read: #{e.message}"
        raise Unavailable, message if @troubles >= PATIENCE

        raise Trouble, message
      rescue Refused, Gone
        @troubles = 0
        raise
      end

      # @return [String] where the redirect leads
      def follow(address, to)
        target = Address.tidy(to, address)
        raise Refused, "#{address} leads to #{to}, which is no web address" unless target
        unless Address.server(target) == Address.server(address)
          raise Refused, "#{address} leads to another server, #{target}. If that is the site you mean, attach that address"
        end

        yield target if block_given?
        target
      end

      # One request
      def ask(address, largest:, types:)
        wait
        uri = URI.parse(address)
        connection(uri).start do |http|
          http.request(Net::HTTP::Get.new(uri, HEADERS)) do |response|
            headers = response.each_header.to_h
            return Reply.new(address:, headers:, body: "") if redirect?(response)

            accept(address, response, types)
            return Reply.new(address:, headers: headers.except("location"), body: body(address, response, largest))
          end
        end
      ensure
        @last = now
      end

      def redirect?(response) = %w[301 302 303 307 308].include?(response.code) && response["location"]

      # The connection goes to the number that was looked at, so that a name cannot
      # mean one computer now and another a moment later. No proxy for the same reason
      def connection(uri)
        Net::HTTP.new(uri.host, uri.port, nil).tap do |http|
          http.use_ssl = true
          http.ipaddr = number(uri.host)
          http.open_timeout = http.read_timeout = http.write_timeout = TIMEOUT
          http.max_retries = 0
        end
      end

      # @return [String] the number of the server
      def number(host)
        numbers = @numbers[host] ||= @look_up.call(host)
        raise Refused, "#{host} is not on the public internet" unless numbers.any? && numbers.all? { Address.public_ip?(it) }

        numbers.first
      end

      # @raise when the answer is not a page
      def accept(address, response, types)
        code = response.code
        case code
        when "200" then nil
        when "404", "410" then raise Gone, "#{address} is not there"
        when "429" then raise Unavailable, "#{address} answered that it is asked too often"
        when /\A5/ then raise Trouble, "the server answered #{code}"
        else raise Refused.new("#{address} answered #{code}", status: code)
        end
        type = response.content_type.to_s.downcase
        raise Refused, "#{address} is of the type #{type.empty? ? "unknown" : type}, not a page" if types && !types.include?(type)
      end

      # @return [String]
      def body(address, response, largest)
        stop  = now + LONGEST
        whole = "".b
        response.read_body do |part|
          whole << part
          raise Refused, "#{address} is too large" if whole.bytesize > largest
          raise Trouble, "it took longer than #{LONGEST} seconds" if now > stop
        end
        whole
      end

      # Waits until the last answer is long enough ago
      def wait
        rest = @last ? @last + pause - now : 0
        sleep(rest) if rest.positive?
      end

      def now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end
