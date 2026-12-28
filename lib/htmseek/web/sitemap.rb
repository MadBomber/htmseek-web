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
      LARGEST = 50_000_000 # bytes, unpacked

      # Part of each stamp. Raise it when pages are read in another way, so that all are read again
      READER = "r1"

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
        @asked    = []
        @complete = true
      end

      # @return [Found, nil] nil when there is no sitemap that names a page
      # @raise [Trouble] when one cannot be asked for just now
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
          next if @asked.include?(address)

          @asked << address
          bytes = @site.sitemap(address) if @asked.size <= MOST && Address.server(address) == Address.server(@site.start)
          bytes ? waiting.concat(take(bytes)) : @complete = false
        end
      end

      # @param bytes [String]
      # @return [Array<String>] the sitemaps that this one names
      def take(bytes)
        xml = parse(unpack(bytes))
        entries(xml, "url").each { |address, changed| @pages[address] ||= changed if @site.page?(address) }
        entries(xml, "sitemap").map(&:first)
      rescue Zlib::Error
        @complete = false
        []
      end

      # @return [Nokogiri::XML::Document] as far as it can be read
      def parse(bytes)
        Nokogiri::XML(bytes) { it.recover.nonet }.tap { |xml| @complete = false if xml.errors.any?(&:fatal?) }
      end

      # @param name [String] "url" or "sitemap"
      # @return [Array<Array(String, String)>] addresses with their lastmod or nil
      def entries(xml, name)
        xml.xpath("/*/*[local-name()='#{name}']").filter_map do |node|
          address = Address.tidy(part(node, "loc"))
          [ address, part(node, "lastmod") ] if address
        end
      end

      # @return [String, nil] what a part of an entry says
      def part(node, name) = node.at_xpath("*[local-name()='#{name}'][normalize-space()]")&.text&.strip

      # @return [String]
      def unpack(bytes)
        return bytes unless bytes.start_with?("\x1F\x8B".b)

        whole = Zlib::GzipReader.new(StringIO.new(bytes)).read(LARGEST + 1).to_s
        @complete = false if whole.bytesize > LARGEST
        whole
      end
    end
  end
end
