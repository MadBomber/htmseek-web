# frozen_string_literal: true

require "test_helper"
require_relative "web_case"

# A website as a source of a collection: what a second reading does with pages that were changed or taken away
class WebReadingTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper
  include FakeWebsite

  setup do
    @client = Htmseek::Web::Source.instance_method(:client)
    replace_client { Htmseek::Http::Client.new(pause: 0, spelling: Htmseek::Web::Address.method(:tidy)) }
    nothing_else
    serve("/a", html("Ferns", "Ferns like shade."))
    serve("/b", html("Slugs", "Slugs eat hostas."))
  end

  teardown { replace_client(@client) }

  # The one that asks the network, by one that does not wait
  def replace_client(method = nil, &block)
    Htmseek::Web::Source.remove_method(:client)
    Htmseek::Web::Source.define_method(:client, method || block)
  end

  def attach(**own)
    ::Source.create(collection_id: make_collection.id, kind: "web", name: "Garden", where: HOME, every_hours: 24, own_settings: { "least_letters" => 0 }.merge(own.transform_keys(&:to_s)))
  end

  # @return [Array] what the reading came to: new, changed, gone, failed
  def read(source)
    reading = source.check
    # The pages are stored. What the models would do with them is not asked for
    Htmseek::Memory::Steps.stub(:request, 0) { perform_enqueued_jobs(only: [ ReadSourceJob, ImportNextDocumentJob ]) }
    reading.refresh.values.values_at(:added, :changed, :gone, :failed)
  end

  def keys(source) = ::Document.live.where(collection_id: source.collection_id).select_order_map(:key)

  test "by its sitemap" do
    serve("/sitemap.xml", urlset("#{HOME}a" => "2026-01-01", "#{HOME}b" => "2026-01-01"))
    source = attach(when_deleted: "forget")

    assert_equal [ 2, 0, 0, 0 ], read(source)
    assert_equal [ 0, 0, 0, 0 ], read(source)
    serve("/sitemap.xml", urlset("#{HOME}a" => "2026-02-02"))
    serve("/a", html("Ferns", "Ferns like rain."))

    assert_equal [ 0, 1, 1, 0 ], read(source)
    assert_equal [ "#{HOME}a" ], keys(source)
  end

  test "by its links, though some pages are too far away to be read" do
    serve("/", html("Home", "A garden.", links: %w[/a /b]))
    serve("/a", html("Ferns", "Ferns like shade.", links: %w[/deep]))
    source = attach(depth: 1)

    assert_equal [ 3, 0, 0, 0 ], read(source)
    assert_equal [ 0, 0, 0, 0 ], read(source)
    serve("/b", status: 404)
    serve("/", html("Home", "A garden with ferns.", links: %w[/a /b]))

    assert_equal [ 0, 1, 1, 0 ], read(source)
    assert_equal [ HOME, "#{HOME}a", "#{HOME}b" ], keys(source)
  end

  test "a page that leads to a login for a while is not forgotten" do
    serve("/", html("Home", "A garden.", links: %w[/a /b]))
    source = attach(when_deleted: "forget")

    assert_equal [ 3, 0, 0, 0 ], read(source)
    serve("/a", status: 302, headers: { "Location" => "https://login.example.net/" })

    assert_equal [ 0, 0, 0 ], read(source).first(3)
    assert_equal [ HOME, "#{HOME}a", "#{HOME}b" ], keys(source)
  end
end
