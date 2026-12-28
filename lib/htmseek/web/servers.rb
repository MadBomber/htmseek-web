# frozen_string_literal: true

require "net/http"
require "openssl"

module Htmseek
  module Web
    # Connects to servers of the public internet, and to no other
    class Servers
      TIMEOUT = 20 # seconds to connect, and to wait for more

      # @param look_up [#call] gives the numbers of a server's name
      def initialize(look_up)
        @look_up = look_up
        @numbers = {}
      end

      # The connection goes to the number that was looked at, so that a name cannot
      # mean one computer now and another a moment later. No proxy for the same reason
      # @param host [String]
      # @return [Net::HTTP] open; the caller closes it
      def connect(host)
        Net::HTTP.start(host, Net::HTTP.https_default_port, nil, nil, nil, nil, ipaddr: number(host), use_ssl: true, max_retries: 0,
                                                            open_timeout: TIMEOUT, read_timeout: TIMEOUT, write_timeout: TIMEOUT)
      end

      # @param host [String]
      # @return [String] the number of the server
      # @raise [Refused] when it is, or may be, a computer nearby
      def number(host)
        numbers = @numbers[host] ||= @look_up.call(host)
        raise Refused, "#{host} is not on the public internet" unless numbers.any? && numbers.all? { Address.public_ip?(it) }

        numbers.first
      end
    end
  end
end
