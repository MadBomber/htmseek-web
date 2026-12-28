# frozen_string_literal: true

module Htmseek
  module Web
    # What a page says of itself in its head, and its server in the headers
    class Head
      # Between the title of a page and the name of its site
      BETWEEN = / [|\u2013\u2014\u00b7\u00bb-] /

      # @param text [String]
      # @return [String] on one line
      def self.squeeze(text) = text.gsub(/[[:space:]]+/, " ").strip

      # @param page [Tree]
      # @param reply [Http::Reply]
      def initialize(page, reply)
        @page  = page
        @reply = reply
      end

      # @return [Array<String>] titles, the best first
      def titles = [ meta("og:title"), headline ].compact

      # @return [String] the name of the site; empty when it has none
      def site = Head.squeeze(meta("og:site_name").to_s)

      # @return [String, nil] another address that the page gives as its own
      def other
        address = @reply.address
        named   = @page.named("link").find { it["rel"] == "canonical" && it["href"] }
        own     = Address.tidy(named["href"], address) if named
        own unless own == address
      end

      # @param word [String] "noindex" or "nofollow"
      def asks?(word)
        robots = @page.named("meta").select { it["name"].to_s.casecmp?("robots") }.map { it["content"] }
        [ @reply.headers["x-robots-tag"], *robots ].join(",").downcase.match?(/\b(?:#{word}|none)\b/)
      end

      private

      def meta(property) = @page.named("meta").find { [ it["property"], it["name"] ].include?(property) }&.[]("content")

      # The title without the name of the site
      def headline = @page.named("title").first&.text.to_s.gsub(/\s+/, " ").split(BETWEEN).first
    end
  end
end
