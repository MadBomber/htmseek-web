# frozen_string_literal: true

require "minitest/autorun"
require "minitest/mock"
require "webmock/minitest"
require "htmseek/contracts" # of the application: its lib folder is where Ruby looks, see README.md
require_relative "../lib/htmseek-web"
require "htmseek/http/made_up"

WebMock.disable_net_connect!

# A made-up website on https://example.org for the tests of the web plugin.
# WebMock fakes the answers, and the server's number is made up, so nothing asks the network
module FakeWebsite
  HOME = "https://example.org/"

  def self.included(test) = test.include(Htmseek::Web)

  # @param path [String]
  # @param answer [Hash] as WebMock's to_return takes it
  def serve(path, body = nil, type: "text/html; charset=utf-8", headers: {}, **answer)
    stub_request(:get, "https://example.org#{path}")
      .to_return(body: body.to_s, headers: { "Content-Type" => type }.merge(headers), **answer)
  end

  # Every other address of the site is not there
  def nothing_else = stub_request(:get, %r{\Ahttps://example\.org/}).to_return(status: 404)

  def html(title, text, links: [], head: "")
    menu = links.map { %(<a href="#{it}">#{it}</a>) }.join(" ")
    "<html><head><title>#{title} | Garden</title>#{head}</head><body><nav>#{menu}</nav><main><h1>#{title}</h1><p>#{text}</p></main></body></html>"
  end

  def urlset(pages)
    urls = pages.map { |address, day| "<url><loc>#{address}</loc>#{"<lastmod>#{day}</lastmod>" if day}</url>" }
    %(<?xml version="1.0"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">#{urls.join}</urlset>)
  end

  # @param settings [Hash] beside a wait of nothing, and pages of any length
  # @param known [Hash{String => Htmseek::KnownEntry}]
  def reading(where: HOME, known: {}, **settings)
    attached = Htmseek::Attached.new(id: 1, name: "Garden", where:, known:, settings: { "pause_seconds" => 0, "least_letters" => 0 }.merge(settings.transform_keys(&:to_s)))
    Htmseek::Web::Source.new(attached)
  end

  def client(pause: 0) = Htmseek::Http::Client.new(pause:, spelling: Htmseek::Web::Address.method(:tidy))

  def page(body, address: "https://example.org/a", headers: { "content-type" => "text/html" })
    Htmseek::Web::Page.new(Htmseek::Http::Reply.new(address:, headers:, body: body.b))
  end
end
