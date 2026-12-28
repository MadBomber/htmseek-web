# frozen_string_literal: true

require "nokogiri"

module Htmseek
  module Web
    # One page of a website, read
    class Page
      # Between the title of a page and the name of its site
      BETWEEN = /\s+[|\u2013\u2014\u00b7\u00bb-]\s+/

      # @param reply [Reply]
      # @raise [Refused] when it is nested too deeply, or has too many attributes
      def initialize(reply)
        @reply = reply
        @html  = Nokogiri::HTML5(reply.text)
      rescue ArgumentError => e
        raise Refused, "#{address} cannot be read as a page: #{e.message}"
      end

      # @return [String] where it came from in the end
      def address = @reply.address

      # @return [Boolean] whether it will be found there tomorrow, too
      def lasting? = @reply.lasting?

      # @return [Array<String>] addresses it leads to, each once; those it asks not to follow are left out
      def links
        return [] if asks?("nofollow")

        base = Address.tidy(@html.at("base[href]")&.[]("href"), address) || address
        @html.css("a[href]:not([href^='#'])").reject { it["rel"].to_s.match?(/\bnofollow\b/i) }
             .filter_map { Address.tidy(it["href"], base) }.uniq
      end

      # @return [String, nil] another address that the page gives as its own
      def other
        own = Address.tidy(@html.at("link[rel=canonical][href]")&.[]("href"), address)
        own unless own == address
      end

      # @param least [Integer] letters that it must have
      # @return [Htmseek::Document]
      # @raise [NoDocument] when it is nothing to keep
      # @raise [Unsure] when it has no text, or hardly any: it may say "back soon"
      def document(least: 0)
        raise NoDocument, "#{address} asks not to be indexed" if asks?("noindex")
        raise Unsure, "#{address} has no text that can be read without running its scripts" if text.empty?
        raise Unsure, "#{address} has hardly any words" if text.length < least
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
        [ content, @html ].compact.lazy.map { it.css("h1") }.find(&:one?)&.text
      end

      # The <title> without the name of the site
      def headline = @html.at("head title, title")&.text.to_s.split(BETWEEN).first

      def meta(property) = @html.at("meta[property='#{property}'], meta[name='#{property}']")&.[]("content")

      # @param word [String] "noindex" or "nofollow"
      def asks?(word)
        told = [ @reply.headers["x-robots-tag"], *@html.css("meta[name]").select { it["name"].casecmp?("robots") }.map { it["content"] } ].join(",").downcase
        told.match?(/\b(?:#{word}|none)\b/)
      end

      def squeeze(text) = text.gsub(/[[:space:]]+/, " ").strip
    end
  end
end
