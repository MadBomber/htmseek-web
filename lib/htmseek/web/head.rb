# frozen_string_literal: true

module Htmseek
  module Web
    # What a page says of itself in its head, and its server in the headers
    class Head
      # Between the title of a page and the name of its site
      BETWEEN = / [|\u2013\u2014\u00b7\u00bb-] /

      # Letters read of what a page or its server asks of robots
      LONGEST = 10_000

      # Words for robots that come with a value after a colon; any other word before a colon is the name of a robot
      VALUED = %w[max-snippet max-image-preview max-video-preview unavailable_after].freeze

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

      # Whole words count, as the page gives up for "noindex" what was read of it before:
      # "max-image-preview:none" asks for nothing, and "otherbot: noindex" not us
      #
      # @param word [String] "noindex" or "nofollow"
      def asks?(word)
        robots = @page.named("meta").select { it["name"].to_s.casecmp?("robots") }.flat_map { Head.words(it["content"]) }
        told   = Head.told(@reply.headers["x-robots-tag"], Http.agent[%r{\A[^\s/]*}])
        (robots + told).intersect?([ word, "none" ])
      end

      # @param content [String, nil] of a meta tag for robots
      # @return [Array<String>] what it asks of every robot; a word with a value, or for one robot, is left out
      def self.words(content) = content.to_s[0, LONGEST].downcase.split(",").map(&:strip).reject { it.include?(":") }

      # A header may speak to one robot by its name, and that holds until it names another.
      # Several headers come as one, so what follows a name in a later one counts as that robot's too
      #
      # @param header [String, nil] X-Robots-Tag
      # @param name [String] ours
      # @return [Array<String>] what it asks of us, or of every robot
      def self.told(header, name)
        ours = true
        header.to_s[0, LONGEST].downcase.split(",").filter_map do |part|
          robot, colon, word = part.partition(":").map(&:strip)
          next (robot if ours) if colon.empty?
          next if VALUED.include?(robot)

          ours = robot == name.downcase
          word if ours
        end
      end

      private

      def meta(property) = @page.named("meta").find { [ it["property"], it["name"] ].include?(property) }&.[]("content")

      # The title without the name of the site
      def headline = @page.named("title").first&.text.to_s.gsub(/\s+/, " ").split(BETWEEN).first
    end
  end
end
