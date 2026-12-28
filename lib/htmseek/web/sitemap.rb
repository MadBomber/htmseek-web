# frozen_string_literal: true

require "nokogiri"
require "stringio"
require "zlib"

module Htmseek
  module Web
    # The pages that a site's sitemaps name
    class Sitemap
      USUAL   = "/sitemap.xml"
      MOST    = 50         # sitemaps
      LARGEST = 10_000_000 # bytes, unpacked. Of a larger one the first part is read
      ALL     = 50_000_000 # bytes of all sitemaps together, then no more are asked for
      PARTS   = 50_000     # pages, or sitemaps, that one names; the standard allows no more
      LONGEST = 2_048      # letters of an address, as the standard says

      # `pages` is address => the text of its lastmod, or nil. `complete` is false
      # when a sitemap could not be read, or not to its end
      Found = Data.define(:pages, :complete) do
        # @param most [Integer] pages
        # @return [Htmseek::Listing]
        def listing(most)
          entries = newest(most).map { |address, changed| Entry.new(key: address, stamp: (changed && "#{changed} #{READER}")) }
          Listing.new(entries:, complete: complete && pages.size <= most)
        end

        # @param most [Integer]
        # @return [Array<Array(String, String)>] the last changed first; those without a day last, as the sitemap has them
        def newest(most)
          dated, others = pages.to_a.partition(&:last)
          (dated.sort_by.with_index { |(_, changed), at| [ changed, -at ] }.reverse + others).first(most)
        end
      end

      # @param site [Site]
      def initialize(site)
        @site     = site
        @pages    = {}
        @asked    = {} # address => its bytes, unpacked
        @complete = true
      end

      # @return [Found, nil] nil when there is no sitemap that names a page
      # @raise [Http::Trouble] when one cannot be asked for just now
      def read
        [ @site.robots.sitemaps, [ USUAL ] ].each do |named|
          @complete = true # names in robots.txt that lead nowhere do not count, if the usual one is there
          follow(named.filter_map { Address.tidy(it, @site.start) })
          return Found.new(pages: @pages, complete: @complete) if @pages.any?
        end
        nil
      end

      private

      # Reads these sitemaps and those that they name
      def follow(addresses)
        waiting = addresses.dup
        while (address = waiting.shift)
          next if @asked.key?(address)
          return @complete = false if enough?

          waiting.concat(take(address))
        end
      end

      def enough? = @asked.size >= MOST || @asked.each_value.sum > ALL

      # @return [Array<String>] the sitemaps that this one names
      def take(address)
        bytes = bytes_of(address)
        InTime.call(address) { read_parts(parse(bytes)) }
      rescue Http::Refused # it takes too long
        @complete = false
        []
      end

      # @param xml [Nokogiri::XML::Document]
      # @return [Array<String>] the sitemaps that it names
      def read_parts(xml)
        entries = entries(xml)
        entries.fetch("url", []).each { |_, page, changed| @pages[page] ||= changed if @site.page?(page) }
        entries.fetch("sitemap", []).map { |_, address, _| address }
      end

      # @return [String] nothing when it cannot be read
      def bytes_of(address)
        @asked[address] = 0
        bytes = @site.sitemap(address) if Address.server(address) == Address.server(@site.start)
        bytes = unpack(bytes.to_s)
        size  = @asked[address] = bytes.bytesize
        @complete = false unless size.between?(1, LARGEST - 1)
        size < LARGEST ? bytes : Http::Letters.up_to_last(bytes, %r{</(?:\w+:)?(?:url|sitemap)>}n)
      rescue Zlib::Error
        @complete = false
        ""
      end

      # @return [Nokogiri::XML::Document] as far as it can be read
      def parse(bytes)
        Nokogiri::XML(bytes) { it.recover.nonet }.tap { |xml| @complete = false if xml.errors.any?(&:fatal?) }
      end

      # Every element is looked at once, and by its name: an XPath cannot be interrupted
      # @return [Hash{String => Array}] "url" and "sitemap" => [name, address, lastmod or nil] of each
      def entries(xml)
        nodes = children(xml.root).first(PARTS + 1)
        @complete = false if nodes.size > PARTS
        nodes.first(PARTS).filter_map { entry(it) }.group_by(&:first)
      end

      def entry(node)
        parts   = children(node).first(20).to_h { [ it.name, words(it) ] }
        address = Address.tidy(parts["loc"]) if parts["loc"]
        [ node.name, address, parts["lastmod"] ] if address
      end

      # @param node [Nokogiri::XML::Element, nil]
      # @return [Enumerator::Lazy<Nokogiri::XML::Element>] those right in it
      def children(node)
        Enumerator.produce(node&.child) { it&.next }.lazy.take_while { !it.nil? }.select(&:element?)
      end

      # Entities that the file makes itself are not looked up: they may be endless
      # @return [String, nil]
      def words(node)
        text = Enumerator.produce(node.child) { it&.next }.lazy.take_while { !it.nil? }.select { it.text? || it.cdata? }.first(20).map(&:text).join.strip
        text unless text.empty? || text.length > LONGEST
      end

      # @return [String]
      def unpack(bytes)
        return bytes unless bytes.start_with?("\x1F\x8B".b)

        Zlib::GzipReader.new(StringIO.new(bytes)).read(LARGEST).to_s
      end
    end
  end
end
