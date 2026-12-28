# frozen_string_literal: true

module Htmseek
  module Web
    # A website, read by its sitemap, or by its links where it has none
    class Source < Htmseek::Source
      # Part of each stamp from a sitemap. Raise it when pages are read in another way, so that all are read again
      READER = "r1"

      def self.about
        SourceInfo.new(kind: "web", title: "Website", description: "The pages of a website, by its sitemap or its links",
                       noun: "websites", where_label: "Starting address", where_hint: "https://example.org/",
                       limit_setting: "limit", text: "page")
      end

      def self.check(where) = Address.problems(where)

      # Two spellings of one address are one place
      def self.place(where) = Address.tidy(where) || super

      # @return [Htmseek::Listing]
      # @raise [Htmseek::Unavailable] when nothing can be known of the site just now
      def list
        found = Sitemap.new(site).read
        found ? named(found) : linked
      rescue Trouble => e
        raise Unavailable, e.message
      end

      # @param entry [Htmseek::Entry]
      # @return [Htmseek::Document]
      def fetch(entry)
        failure = failures[entry.key]
        raise failure if failure

        site.page(entry.key).document
      rescue NoDocument => e
        # STOPGAP(6.2): a source cannot say "this is nothing to keep". Gone comes nearest: the core then treats it as not listed
        raise Gone, e.message
      end

      # @param host [String]
      # @return [Array<String>] the numbers of a server
      def look_up(host) = Address.look_up(host)

      private

      def failures = @failures ||= {}

      def site
        @site ||= Site.new(attached.where, Client.new(pause: setting("pause_seconds", 2), look_up: method(:look_up)))
      end

      # The newest first, those without a day last and in the order of the sitemap
      # @param found [Sitemap::Found]
      def named(found)
        most    = setting("most_pages", 200)
        pages   = found.pages.sort_by.with_index { |(_, changed), at| [ changed ? 0 : 1, changed.to_s.tr("0-9", "9876543210"), at ] }
        entries = pages.first(most).map { |address, changed| Entry.new(key: address, stamp: (changed && "#{changed} #{READER}")) }
        Listing.new(entries:, complete: found.complete && pages.size <= most)
      end

      def linked
        crawl = Crawl.new(site, depth: setting("depth", 3), most: setting("most_pages", 200))
        @failures = crawl.failures
        crawl.listing
      end

      def setting(key, otherwise) = attached.settings.fetch(key, otherwise)
    end
  end
end
