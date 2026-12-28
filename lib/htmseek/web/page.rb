# frozen_string_literal: true

module Htmseek
  module Web
    # One page of a website, read
    class Page
      # Between the title of a page and the name of its site
      BETWEEN = / [|\u2013\u2014\u00b7\u00bb-] /

      # Links that are followed from one page, and letters of a link: a longer one is none
      MOST = 2_000

      # @param reply [Http::Reply]
      # @raise [Http::Refused] when it is nested too deeply, has too many parts, or takes too long
      def initialize(reply)
        @reply = reply
        @html  = InTime.call(address) { Tree.read(reply.text) }
        @seen  = InTime.call(address) { Hidden.without(@html) }
      rescue ArgumentError => e
        raise Http::Refused, "#{Http::Address.shown(address)} cannot be read as a page: #{e.message}"
      end

      # @return [String] where it came from in the end
      def address = @reply.address

      # @return [Boolean] whether it will be found there tomorrow, too
      def lasting? = @reply.lasting?

      # @return [Array<String>] addresses it leads to, each once; those it asks not to follow are left out
      def links
        return [] if asks?("nofollow")

        InTime.call(address) do
          base = Address.tidy(@html.first("base") { it["href"] }&.[]("href"), address) || address
          hrefs.first(MOST).filter_map { Address.tidy(it, base) }.uniq
        end
      end

      # @return [Boolean] whether it has more links than are followed
      def more_links? = hrefs.size > MOST

      # @return [String, nil] another address that the page gives as its own
      def other
        own = Address.tidy(@html.first("link") { it["rel"] == "canonical" && it["href"] }&.[]("href"), address)
        own unless own == address
      end

      # @param least [Integer] letters that it must have
      # @return [Htmseek::Document]
      # @raise [Htmseek::Skip] when it is nothing to keep
      # @raise [Thin] when it has no text, or hardly any
      def document(least: 0)
        InTime.call(address) do
          check(least)
          whole
        end
      end

      # @return [String] its heading, or else what its head says, or else its address
      def title
        @title ||= [ heading, meta("og:title"), headline ].compact.map { squeeze(it) }.find { !it.empty? } || address
      end

      # @return [String] Markdown, without the title at its start
      def text = @text ||= content ? untitled(Markdown.of(content.root)) : ""

      # @return [String] the name of the site, or else of its server
      def site
        name = squeeze(meta("og:site_name").to_s)
        name.empty? ? Address.server(address) : name
      end

      private

      def whole
        Document.new(title:, text:, address:, date: Byline.date(@html, address), facets: { "site" => site },
                     people: Byline.names(@html).map { Person.new(name: it) }, note: Noted.of(@reply))
      end

      def untitled(text)
        mark = "#{text[/\A#+ /]}#{title}"
        return text unless text.start_with?("#") && text.start_with?(mark)

        rest = text[mark.length..]
        rest.match?(/\A\s*(?:\n|\z)/) ? rest.lstrip : text
      end

      def hrefs
        @hrefs ||= @html.elements.select { link?(it) }.map { it["href"] }
      end

      def link?(element)
        href = element["href"]
        element.name == "a" && href && !href.start_with?("#") && href.length <= MOST && !element["rel"].to_s.match?(/\bnofollow\b/i)
      end

      def check(least)
        error, reason = if asks?("noindex") then [ Skip, "asks not to be indexed" ]
        elsif text.empty? then [ Thin, "has no text that can be read without running its scripts" ]
        elsif text.length < least then [ Thin, "has hardly any words" ]
        elsif Content.index?(content) then [ Skip, "only leads to other pages" ]
        end
        raise error, "#{Http::Address.shown(address)} #{reason}" if error
      end

      def content = @content ||= Content.of(@seen)

      # The heading of the text, if there is only one
      def heading
        [ content, @seen ].compact.lazy.map { |tree| tree.elements.select { it.name == "h1" } }.find(&:one?)&.first&.text
      end

      # The title of the page without the name of the site
      def headline = @html.first("title")&.text.to_s.gsub(/\s+/, " ").split(BETWEEN).first

      def meta(property) = @html.first("meta") { [ it["property"], it["name"] ].include?(property) }&.[]("content")

      # @param word [String] "noindex" or "nofollow"
      def asks?(word)
        told = [ @reply.headers["x-robots-tag"], *@html.elements.select { it.name == "meta" && it["name"].to_s.casecmp?("robots") }.map { it["content"] } ].join(",").downcase
        told.match?(/\b(?:#{word}|none)\b/)
      end

      def squeeze(text) = text.gsub(/[[:space:]]+/, " ").strip
    end
  end
end
