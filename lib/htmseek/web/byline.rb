# frozen_string_literal: true

require "date"
require "json"

module Htmseek
  module Web
    # Who wrote a page, and when, as the page itself says it
    module Byline
      DATES = [ "meta[property='article:published_time']", "meta[itemprop=datePublished]", "[itemprop=datePublished]",
                "meta[name=date]", "meta[name='dc.date']", "meta[name='DC.date']", "meta[name=pubdate]",
                "article time[datetime]", "main time[datetime]" ].freeze

      NAMES = [ "meta[name=author]", "meta[name='dc.creator']", "meta[name='DC.creator']", "meta[property='article:author']",
                "[itemprop=author] [itemprop=name]", "[itemprop=author]", "article [rel=author]", "main [rel=author]",
                ".byline .author", ".post-author", ".byline" ].freeze

      # A date in an address, such as /2026/03/04/
      DATED = %r{/((?:19|20)\d\d)[/-](\d\d)[/-](\d\d)(?:[/-]|\z)}

      # A date that people read, such as May 28, 2024 or 28 May 2024
      WRITTEN = /\A(?:(?:published|posted|written)(?: on)?:? )?((?:[a-z]{3,9}\.? \d{1,2}(?:st|nd|rd|th)?,?|\d{1,2}\.? [a-z]{3,9}\.?,?) (?:19|20)\d\d)\z/i

      LONGEST_NAME = 80

      module_function

      # @param page [Nokogiri::HTML5::Document]
      # @param address [String]
      # @return [Date, nil]
      def date(page, address)
        told = works(page).map { it["datePublished"] } + DATES.map { value(page.at(it)) }
        told.lazy.filter_map { day(it) }.first || day(address[DATED] && $~.captures.join("-")) || written(page)
      end

      # @return [Date, nil] of an article, the date that stands by itself on the page, or that does so most often;
      #   of several that are alike, nobody knows which it is
      def written(page)
        return unless article?(page)

        told = page.css("body *").select { it.element_children.empty? }.filter_map { it.text.gsub(/[[:space:]]+/, " ").strip[WRITTEN, 1] }
        (first, most), (_, next_most) = told.tally.max_by(2, &:last)
        Date.parse(first) if first && most != next_most
      rescue Date::Error
        nil
      end

      # @return [Boolean] whether somebody wrote it at one time. A first page has dates too, but of other pages
      def article?(page) = names(page).any? || !page.at("meta[property='og:type'][content=article]").nil?

      # @return [Array<String>] names, each once
      def names(page)
        told = works(page).lazy.map { authors(it["author"]) }.find(&:any?)
        told || NAMES.lazy.map { |css| page.css(css).filter_map { name(value(it)) }.uniq }.find(&:any?) || []
      end

      # @return [Array<Hash>] what schema.org data says of the page
      def works(page)
        page.css("script[type='application/ld+json']").flat_map { flat(data(it.text)) }
            .select { Array(it["@type"]).any? { |type| type.to_s.match?(/Article|Posting|Report|WebPage/) } }
            .sort_by.with_index { |work, at| [ Array(work["@type"]).include?("WebPage") ? 1 : 0, at ] }
      end

      # @param json [String]
      # @return [Object, nil] nil for what is no JSON
      def data(json)
        JSON.parse(json)
      rescue JSON::ParserError
        nil
      end

      # @return [Array<Hash>]
      def flat(data)
        case data
        when Array then data.flat_map { flat(it) }
        when Hash then [ data, *flat(data["@graph"]) ]
        else []
        end
      end

      # @param told [String, Hash, Array, nil] an author as schema.org has it
      def authors(told)
        list = told.is_a?(Array) ? told : [ told ]
        list.flat_map { it.is_a?(Hash) ? it["name"] : it }.filter_map { name(it) }.uniq
      end

      # @return [String, nil] nil for what is no name, such as the address of a profile
      def name(text)
        plain = text.to_s.gsub(/[[:space:]]+/, " ").strip.sub(/\A(?:written |posted )?by:? /i, "")
        plain unless plain.empty? || plain.length > LONGEST_NAME || plain.match?(%r{\Ahttps?://|\A@?\d+\z})
      end

      def value(node) = node && (node["content"] || node["datetime"] || node.text)

      # @return [Date, nil]
      def day(text)
        plain = text.to_s.strip
        Date.iso8601(plain[0, 10]) if plain.match?(/\A\d{4}-\d\d-\d\d/)
      rescue Date::Error
        nil
      end
    end
  end
end
