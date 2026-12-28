# frozen_string_literal: true

require "nokogiri"

module Htmseek
  module Web
    # One page of a website, read
    class Page
      # Between the title of a page and the name of its site
      BETWEEN = /\s+[|\u2013\u2014\u00b7\u00bb-]\s+/

      # @return [String] where it came from in the end
      attr_reader :address

      # @param reply [Client::Reply]
      def initialize(reply)
        @address = reply.address
        @headers = reply.headers
        @html    = Nokogiri::HTML5(utf8(reply.body, reply.charset))
      end

      # @return [Array<String>] addresses it leads to, each once; those it asks not to follow are left out
      def links
        return [] if asks?("nofollow")

        base = Address.tidy(@html.at("base[href]")&.[]("href"), address) || address
        @html.css("a[href]").reject { it["rel"].to_s.match?(/\bnofollow\b/i) || it["href"].start_with?("#") }
             .filter_map { Address.tidy(it["href"], base) }.uniq
      end

      # @return [String, nil] the address that the page gives as its own
      def canonical = Address.tidy(@html.at("link[rel=canonical][href]")&.[]("href"), address)

      # @return [Htmseek::Document]
      # @raise [NoDocument] when it is nothing to keep
      # @raise [Refused] when it has no text
      def document
        raise NoDocument, "#{address} asks not to be indexed" if asks?("noindex")
        raise Refused, "#{address} has no text that can be read without running its scripts" if text.empty?
        raise NoDocument, "#{address} only leads to other pages" if Content.index?(content)

        Document.new(title:, text:, address:, date: Byline.date(@html, address), facets: { "site" => site },
                     people: Byline.names(@html).map { Person.new(name: it) })
      end

      # @return [String] its heading, or else what its head says, or else its address
      def title
        @title ||= [ heading, meta("og:title"), headline ].compact.map { squeeze(it) }.find { !it.empty? } || address
      end

      # @return [String] Markdown, without the title at its start
      def text = @text ||= content ? Markdown.of(content).sub(/\A#+ #{Regexp.escape(title)}\s*(?:\n+|\z)/, "") : ""

      # @return [String] the name of the site, or else of its server
      def site
        name = squeeze(meta("og:site_name").to_s)
        name.empty? ? Address.server(address) : name
      end

      private

      def content = @content ||= Content.of(@html)

      # The heading of the text, if there is only one
      def heading
        found = content&.css("h1").to_a
        found = @html.css("h1") unless found.one?
        found.first.text if found.one?
      end

      # The <title> without the name of the site
      def headline = @html.at("head title, title")&.text.to_s.split(BETWEEN).first

      def meta(property) = @html.at("meta[property='#{property}'], meta[name='#{property}']")&.[]("content")

      # @param word [String] "noindex" or "nofollow"
      def asks?(word)
        told = [ @headers["x-robots-tag"], *@html.css("meta[name]").select { it["name"].casecmp?("robots") }.map { it["content"] } ].join(",").downcase
        told.match?(/\b(?:#{word}|none)\b/)
      end

      def squeeze(text) = text.gsub(/[[:space:]]+/, " ").strip

      # @param body [String] bytes
      # @param charset [String, nil] as the server says
      # @return [String] UTF-8, or the bytes when only the page can say what they are
      def utf8(body, charset)
        encoding = Encoding.find(charset) if charset
        return body.dup.force_encoding(encoding).encode("UTF-8", invalid: :replace, undef: :replace).scrub if encoding

        plain = body.dup.force_encoding("UTF-8")
        plain.valid_encoding? ? plain : body
      rescue ArgumentError, EncodingError
        utf8(body, nil)
      end
    end
  end
end
