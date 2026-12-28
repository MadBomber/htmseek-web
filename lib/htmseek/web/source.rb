# frozen_string_literal: true

module Htmseek
  module Web
    # A website, read by its sitemap, or by its links where it has none
    class Source < Htmseek::Source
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
        most  = setting("most_pages", 200)
        found ? found.listing(most) : crawl(most)
      rescue Trouble => e
        raise Unavailable, e.message
      end

      # @param entry [Htmseek::Entry]
      # @return [Htmseek::Document]
      def fetch(entry)
        key = entry.key
        raise failures[key] if failures.key?(key)

        site.page(key).document
      rescue NoDocument => e
        # STOPGAP(6.2): a source cannot say "this is nothing to keep". Gone comes nearest: the core then treats it as not listed
        raise Gone, e.message
      end

      private

      def failures = @failures ||= {}

      def site = @site ||= Site.new(attached.where, client)

      def client = Client.new(pause: setting("pause_seconds", 2))

      def crawl(most)
        crawl = Crawl.new(site, depth: setting("depth", 3))
        @failures = crawl.failures
        crawl.listing(most:)
      end

      def setting(key, otherwise) = attached.settings.fetch(key, otherwise)
    end
  end
end
