# frozen_string_literal: true

module Htmseek
  module Web
    # Addresses of pages: one spelling for each, and which of them may be attached
    module Address
      # What only says where a reader came from
      TRACKING = /\A(?:utm_\w+|fbclid|gclid|msclkid|mc_cid|mc_eid)(?:=|\z)/

      # Names that mean a computer nearby
      NEARBY = /(?:\A|\.)(?:localhost|local|internal|intranet|lan|home|arpa)\z/

      # Endings of what is no page
      FILES = /\.(?:7z|atom|avi|bmp|bz2|css|csv|dmg|docx?|epub|exe|gif|gz|ico|iso|jpe?g|js|json|m4a|m4v|mov|mp3|mp4|mpe?g|odt|ogg|pdf|png|pptx?|rar|rss|svg|tar|tgz|tiff?|txt|wav|webm|webp|woff2?|xlsx?|xml|zip)\z/i

      module_function

      # @param text [String] an address as somebody wrote it
      # @param base [String, nil] the page it was written in
      # @return [String, nil] its one spelling, always with https; nil for what is no web address
      def tidy(text, base = nil)
        uri = Http::Address.parse(text, base)
        Http::Address.spell(uri, scheme: "https", query: untracked(uri.query)) if Http::Address.web?(uri)
      end

      # @param query [String, nil]
      # @return [String] without what tracks readers
      def untracked(query) = Http::Address.even(query.to_s).split("&").reject { it.empty? || it.match?(TRACKING) }.join("&")

      # @param address [String]
      # @return [String] its path, without the query
      def path(address) = Http::Address.rest(address)[/\A[^?]*/]

      # @param start [String] a tidy address
      # @return [String] what the path of all pages below it begins with, but for a "/"
      def folder(start) = path(start).sub(%r{/[^/]*\.(?:html?|php|aspx?|jsp)\z}i, "").chomp("/")

      # @return [String] server and port
      def server(address) = Http::Address.server(address)

      def file?(address) = path(address).match?(FILES)

      # @return [Array<String>] why this cannot be a starting address, in words
      def problems(where)
        uri  = Http::Address.parse(where)
        host = uri.host if uri.is_a?(URI::HTTPS)
        return [ "must be an address that begins with https://, such as https://example.org/" ] unless host

        { "must not have a name or a password in it" => uri.userinfo,
          "must not name a port" => uri.port != uri.default_port,
          "must be the address of a public website" => !(public_name?(host) || (Http.intranet? && nearby_name?(host))),
          "must be the address of a page, not of a file" => file?(tidy(where)) }.select { |_, wrong| wrong }.keys
      end

      # @param host [String] a name with a dot, neither a number nor a computer nearby
      def public_name?(host) = host.match?(/\.[a-z][a-z0-9-]*\.?\z/i) && !host.downcase.chomp(".").match?(NEARBY)

      # @param host [String] any name but that of the server itself
      def nearby_name?(host) = host.match?(/(?:\A|\.)[a-z][a-z0-9-]*\.?\z/i) && !host.match?(/(?:\A|\.)localhost\.?\z/i)
    end
  end
end
