# frozen_string_literal: true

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
        InTime.call(address) { note(SitemapFile.new(bytes)) }
      rescue Http::Refused # it takes too long
        @complete = false
        []
      end

      # @param file [SitemapFile]
      # @return [Array<String>] the sitemaps that it names
      def note(file)
        file.entries("url").each { |page, changed| @pages[page] ||= changed if @site.page?(page) }
        @complete = false unless file.whole?
        file.entries("sitemap").map(&:first)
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

      # @return [String]
      def unpack(bytes)
        return bytes unless bytes.start_with?("\x1F\x8B".b)

        Zlib::GzipReader.new(StringIO.new(bytes)).read(LARGEST).to_s
      end
    end
  end
end
