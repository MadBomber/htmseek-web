# frozen_string_literal: true

module Htmseek
  module Web
    # A website, read by its sitemap, or by its links where it has none
    class Source < Htmseek::Source
      HINT = "Such as https://example.org/blog/. Only this page and those below it are read; for the whole site give https://example.org/"

      def self.about
        SourceInfo.new(kind: "web", title: "Website", description: "The pages of a website, by its sitemap or its links",
                       noun: "websites", format: :markdown, where_label: "Starting address", where_hint: HINT,
                       limit_setting: "limit", text: "page")
      end

      def self.check(where) = Address.problems(where)

      # Two spellings of one address are one place
      def self.place(where) = Address.tidy(where) || super

      # @return [Htmseek::Listing]
      # @raise [Htmseek::Unavailable] when nothing can be known of the site just now
      def list
        found = Sitemap.new(site).read
        most  = site.at_most(setting("most_pages", 200))
        found ? found.listing(most) : crawl(most)
      rescue Http::Trouble => e
        raise Unavailable, e.message
      end

      # @param entry [Htmseek::Entry]
      # @return [Htmseek::Document, :unchanged]
      # @raise [Htmseek::Skip] there is nothing to keep
      def fetch(entry)
        key = entry.key
        raise failures[key] if failures.key?(key)

        page = site.page(key, note: Noted.before(attached.known[key]))
        page == UNCHANGED ? page : page.document(least:)
      end

      private

      def failures = @failures ||= {}

      def site = @site ||= Site.new(attached.where, client)

      def client = Http::Client.new(pause: setting("pause_seconds", 2), spelling: Address.method(:tidy))

      def least = setting("least_letters", 250)

      # The core waits for a listing as long as the source's reading_minutes say, and stores nothing of a
      # reading whose listing took longer. So the links are followed for half of that
      def crawl(most)
        crawl = Crawl.new(site, depth: setting("depth", 3), least:, seconds: setting("reading_minutes", 60) * 30)
        @failures = crawl.failures
        crawl.listing(most:)
      end

      def setting(key, otherwise) = attached.settings.fetch(key, otherwise)
    end
  end
end
