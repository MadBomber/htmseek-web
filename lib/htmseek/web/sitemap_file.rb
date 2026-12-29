# frozen_string_literal: true

require "nokogiri"

module Htmseek
  module Web
    # One sitemap. Every element of it is looked at once, by its name: an XPath cannot be interrupted
    class SitemapFile
      PARTS   = 50_000 # pages, or sitemaps, that one names; the standard allows no more
      LONGEST = 2_048  # letters of an address, as the standard says

      # @param bytes [String] XML, read as far as it can be
      def initialize(bytes)
        @xml = Nokogiri::XML(bytes) { it.recover.nonet }
      end

      # @return [Boolean] whether it could be read to its end
      def whole? = nodes.size <= PARTS && @xml.errors.none?(&:fatal?)

      # @param name [String] "url" or "sitemap"
      # @return [Array<Array(String, String)>] addresses with their lastmod or nil
      def entries(name) = nodes.first(PARTS).select { it.name == name }.filter_map { entry(it) }

      private

      def nodes = @nodes ||= children(@xml.root).select(&:element?).first(PARTS + 1)

      def entry(node)
        parts   = children(node).select(&:element?).first(20).to_h { [ it.name, words(it) ] }
        address = parts["loc"]&.then { Address.tidy(it) }
        [ address, parts["lastmod"] ] if address
      end

      # Entities that the file makes itself are not looked up: they may be endless
      # @return [String, nil]
      def words(node)
        text = children(node).select { it.text? || it.cdata? }.first(20).map(&:text).join.strip
        text unless text.empty? || text.length > LONGEST
      end

      # @param node [Nokogiri::XML::Node, nil]
      # @return [Enumerator::Lazy<Nokogiri::XML::Node>] what is right in it
      def children(node) = Enumerator.produce(node&.child) { it.next }.lazy.take_while { !it.nil? }
    end
  end
end
