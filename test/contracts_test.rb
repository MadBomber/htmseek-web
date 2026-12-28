# frozen_string_literal: true

require_relative "web_case"

# What every source promises, of a site with a sitemap
class WebSitemapContractTest < Minitest::Test
  include Htmseek::Contracts::Source
  include FakeWebsite

  def setup
    @site = { "/ferns" => [ "2026-01-02", "Ferns like shade." ], "/slugs" => [ "2026-02-03", "Slugs eat hostas." ] }
    stub_request(:get, %r{\Ahttps://example\.org/}).to_return { |request| answer(request.uri.path) }
  end

  def teardown = WebMock.reset!

  def answer(path)
    return { body: urlset(@site.map { |at, (day, _)| [ "https://example.org#{at}", day ] }) } if path == "/sitemap.xml"
    return { status: 404 } unless @site[path]

    { body: html(path, @site[path].last), headers: { "Content-Type" => "text/html" } }
  end

  def source    = reading
  def bad_where = "http://localhost/"
  def down!     = stub_request(:get, %r{\Ahttps://example\.org/}).to_timeout
  def edit!     = @site["/ferns"] = [ "2026-03-04", "Ferns like rain." ]
  def vanish!   = @site.delete("/slugs")
end

# The same promises, of a site whose links have to be followed
class WebCrawlContractTest < Minitest::Test
  include Htmseek::Contracts::Source
  include FakeWebsite

  def setup
    @site = { "/" => "A garden.", "/ferns" => "Ferns like shade.", "/slugs" => "Slugs eat hostas." }
    stub_request(:get, %r{\Ahttps://example\.org/}).to_return do |request|
      text = @site[request.uri.path]
      text ? { body: html(request.uri.path, text, links: @site.keys), headers: { "Content-Type" => "text/html" } } : { status: 404 }
    end
  end

  def teardown = WebMock.reset!

  def source    = reading
  def bad_where = "ftp://example.org/"
  def down!     = stub_request(:get, %r{\Ahttps://example\.org/}).to_timeout
  def edit!     = @site["/ferns"] = "Ferns like rain."
  def vanish!   = @site.delete("/slugs")
end

class WebFacetsContractTest < Minitest::Test
  include Htmseek::Contracts::Facets

  def facets = Htmseek::Web::FACETS

  def documents
    [ Htmseek::Document.new(title: "A", text: "a", date: Date.new(2026, 1, 2), facets: { "site" => "Garden" },
                            people: [ Htmseek::Person.new(name: "Ann Lee") ]) ]
  end
end

class WebSettingsContractTest < Minitest::Test
  include Htmseek::Contracts::Settings

  def settings_file = Pathname(__dir__).join("../../../plugins/web/config/settings.yml")
end
