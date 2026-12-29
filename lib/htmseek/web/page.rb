# frozen_string_literal: true

module Htmseek
  module Web
    # One page of a website, read
    class Page
      # @param reply [Http::Reply]
      # @raise [Http::Refused] when it is nested too deeply, has too many parts, or takes too long
      def initialize(reply)
        @reply = reply
        @html, @seen = InTime.call(address) do
          html = Tree.read(reply.text)
          [ html, Hidden.without(html) ]
        end
      rescue ArgumentError => e
        raise Http::Refused, "#{Http::Address.shown(address)} cannot be read as a page: #{e.message}"
      end

      # @return [String] where it came from in the end
      def address = @reply.address

      # @return [Boolean] whether it will be found there tomorrow, too
      def lasting? = @reply.lasting?

      # @return [Array<String>] addresses it leads to, each once; those it asks not to follow are left out
      def links = head.asks?("nofollow") ? [] : InTime.call(address) { all_links.to_a }

      # @return [Boolean] whether it has more links than are followed
      def more_links? = all_links.more?

      # @return [String, nil] another address that the page gives as its own
      def other = head.other

      # @param least [Integer] letters that it must have
      # @return [Htmseek::Document]
      # @raise [Htmseek::Skip] when it is nothing to keep
      # @raise [Thin] when it has no text, or hardly any
      def document(least: 0)
        InTime.call(address) do
          check(least)
          Document.new(title:, text:, address:, date: Byline.date(@html, address), facets: { "site" => site },
                       people: Byline.names(@html).map { Person.new(name: it) }, note: Noted.of(@reply))
        end
      end

      # @return [String] its heading, or else what its head says, or else its address
      def title = @title ||= [ *heading, *head.titles ].map { Head.squeeze(it) }.find { !it.empty? } || address

      # @return [String] Markdown, without the title at its start
      def text = @text ||= content ? Markdown.of(content.root, title:) : ""

      # @return [String] the name of the site, or else of its server
      def site
        name = head.site
        name.empty? ? Address.server(address) : name
      end

      private

      def head = @head ||= Head.new(@html, @reply)

      def all_links = @all_links ||= Links.new(@html, address)

      def content = @content ||= Content.of(@seen)

      # A page that asks not to be indexed gives up what was read of it before. A thin one
      # may say "back soon", so its earlier text stays
      def check(least)
        shown = Http::Address.shown(address)
        raise Skip.new("#{shown} asks not to be indexed", keep: false) if head.asks?("noindex")

        error, reason = if text.empty? then [ Thin, "has no text that can be read without running its scripts" ]
        elsif text.length < least then [ Thin, "has hardly any words" ]
        elsif Overview.of?(content) then [ Skip, "only leads to other pages" ]
        end
        raise error, "#{shown} #{reason}" if error
      end

      # The heading of the text, if there is only one
      def heading = [ content, @seen ].compact.lazy.map { it.named("h1") }.find(&:one?)&.first&.text
    end
  end
end
