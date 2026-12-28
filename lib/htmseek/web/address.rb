# frozen_string_literal: true

require "ipaddr"
require "socket"
require "uri"

module Htmseek
  module Web
    # Addresses of pages: one spelling for each, and which of them may be asked
    module Address
      # What only says where a reader came from
      TRACKING = /\A(?:utm_\w+|fbclid|gclid|msclkid|mc_cid|mc_eid)(?:=|\z)/

      # Names that mean a computer nearby
      NEARBY = /(?:\A|\.)(?:localhost|local|internal|intranet|lan|home|arpa)\z/

      # Endings of what is no page
      FILES = /\.(?:7z|atom|avi|bmp|bz2|css|csv|dmg|docx?|epub|exe|gif|gz|ico|iso|jpe?g|js|json|m4a|m4v|mov|mp3|mp4|mpe?g|odt|ogg|pdf|png|pptx?|rar|rss|svg|tar|tgz|tiff?|txt|wav|webm|webp|woff2?|xlsx?|xml|zip)\z/i

      # Networks that are not the public internet, beside those that IPAddr knows
      CLOSED = %w[0.0.0.0/8 100.64.0.0/10 192.0.0.0/24 198.18.0.0/15 224.0.0.0/3 ::/128 64:ff9b::/96 ff00::/8].map { IPAddr.new(it) }.freeze

      module_function

      # @param text [String] an address as somebody wrote it
      # @param base [String, nil] the page it was written in
      # @return [String, nil] its one spelling; nil for what is no web address
      def tidy(text, base = nil)
        uri  = parse(text, base)
        host = uri.host if uri.is_a?(URI::HTTP)
        return unless host

        "https://#{host.downcase}#{port(uri)}#{uri.path.sub(/\A\z/, "/")}#{query(uri.query)}"
      end

      # @return [URI, nil]
      def parse(text, base = nil)
        plain = text.to_s.strip.gsub(/[^\x21-\x7e]|["<>\\^`{|}]/) { |odd| odd.bytes.map { format("%%%02X", it) }.join }
        base ? URI.join(base, plain) : URI.parse(plain)
      rescue URI::Error
        nil
      end

      # @return [String] the port, if it is not the usual one
      def port(uri)
        number = uri.port
        number == uri.default_port ? "" : ":#{number}"
      end

      # @return [String] the query without what tracks readers, with its "?"
      def query(text)
        kept = text.to_s.split("&").reject { it.empty? || it.match?(TRACKING) }
        kept.empty? ? "" : "?#{kept.join("&")}"
      end

      # @return [String] server and port
      def server(address) = address[%r{\Ahttps://([^/?#]+)}, 1].to_s

      def file?(address) = address[%r{\Ahttps://[^/]+([^?]*)}, 1].to_s.match?(FILES)

      # @return [Array<String>] why this cannot be a starting address, in words
      def problems(where)
        uri  = parse(where)
        host = uri.host if uri.is_a?(URI::HTTPS)
        return [ "must be an address that begins with https://, such as https://example.org/" ] unless host

        { "must not have a name or a password in it" => uri.userinfo,
          "must not name a port" => uri.port != uri.default_port,
          "must be the address of a public website" => !public_name?(host),
          "must be the address of a page, not of a file" => file?(tidy(where)) }.select { |_, wrong| wrong }.keys
      end

      # @param host [String] a name with a dot, neither a number nor a computer nearby
      def public_name?(host) = host.match?(/\.[a-z][a-z0-9-]*\.?\z/i) && !host.downcase.chomp(".").match?(NEARBY)

      # @param ip [String]
      def public_ip?(ip)
        number = IPAddr.new(ip).native
        !(number.loopback? || number.private? || number.link_local? || CLOSED.any? { it.family == number.family && it.include?(number) })
      end

      # @param host [String]
      # @return [Array<String>] its numbers, those of the old internet first
      # @raise [SocketError] when there is no such name
      def look_up(host)
        Addrinfo.getaddrinfo(host, nil, nil, :STREAM).sort_by { it.ipv4? ? 0 : 1 }.map(&:ip_address)
      end
    end
  end
end
