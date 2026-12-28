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
      CLOSED = %w[0.0.0.0/8 100.64.0.0/10 192.0.0.0/24 198.18.0.0/15 224.0.0.0/3 ::/128 64:ff9b::/96 64:ff9b:1::/48
                  2001::/32 2002::/16 fec0::/10 ff00::/8].map { IPAddr.new(it) }.freeze

      module_function

      # @param text [String] an address as somebody wrote it
      # @param base [String, nil] the page it was written in
      # @return [String, nil] its one spelling; nil for what is no web address
      def tidy(text, base = nil)
        uri  = parse(text, base)
        host = uri.host if uri.is_a?(URI::HTTP)
        return unless host

        "https://#{host.downcase}#{port(uri)}#{straight(even(uri.path))}#{query(even(uri.query.to_s))}"
      end

      # @return [URI, nil]
      def parse(text, base = nil)
        plain = escape(text.to_s.strip)
        base ? URI.join(base, plain) : URI.parse(plain)
      rescue URI::Error
        nil
      end

      # @param text [String] in any letters
      # @return [String] with every byte that may not be in an address written as %XX
      def escape(text) = text.b.gsub(/[^\x21-\x7e]|["<>\\^`{|}]/n) { format("%%%02X", it.ord) }.force_encoding("UTF-8")

      # @param text [String] a part of an address
      # @return [String] with %XX only where it is needed, and in capital letters
      def even(text)
        text.gsub(/%\h\h/) do |code|
          letter = code[1, 2].hex.chr
          letter.match?(/[A-Za-z0-9._~-]/) ? letter : code.upcase
        end
      end

      # @param path [String]
      # @return [String] without "." and ".." in it
      def straight(path)
        steps = path.split("/", -1).drop(1)
        steps << "" if %w[. ..].include?(steps.last)
        kept = steps.each_with_object([]) do |step, way|
          case step
          when "." then nil
          when ".." then way.pop
          else way << step
          end
        end
        "/#{kept.join("/")}"
      end

      # @param address [String]
      # @return [String] its path, without the query
      def path(address) = address[%r{\Ahttps://[^/]+([^?]*)}, 1].to_s

      # @param start [String] a tidy address
      # @return [String] what the path of all pages below it begins with, but for a "/"
      def folder(start) = path(start).sub(%r{/[^/]*\.(?:html?|php|aspx?|jsp)\z}i, "").chomp("/")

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

      def file?(address) = path(address).match?(FILES)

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
