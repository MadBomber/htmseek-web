# frozen_string_literal: true

require_relative "web_case"

class WebSourceTest < Minitest::Test
  include FakeWebsite

  def setup    = nothing_else
  def teardown = WebMock.reset!

  def keys(listing) = listing.entries.map { it.key.delete_prefix("https://example.org") }

  def entry(path) = Htmseek::Entry.new(key: "https://example.org#{path}")

  def index(*names) = "<sitemapindex>#{names.map { "<sitemap><loc>https://example.org#{it}</loc></sitemap>" }.join}</sitemapindex>"

  # Sitemaps

  def test_the_newest_come_first_and_other_servers_and_files_not_at_all
    serve("/sitemap.xml", urlset("https://example.org/old" => "2025-01-01", "https://example.org/none" => nil, "http://example.org/new" => "2026-01-01",
                                 "https://elsewhere.org/a" => "2026-02-02", "https://example.org/a.pdf" => "2026-02-02"))
    listing = reading.list

    assert_equal %w[/new /old /none], keys(listing)
    assert_equal [ "2026-01-01 r1", "2025-01-01 r1", nil ], listing.entries.map(&:stamp)
    assert listing.complete
  end

  def test_sitemaps_of_sitemaps_and_packed_ones
    serve("/robots.txt", "Sitemap: https://example.org/all.xml")
    serve("/all.xml", index("/one.xml", "/two.xml.gz", "/all.xml"))
    serve("/one.xml", urlset("https://example.org/a" => nil))
    serve("/two.xml.gz", Zlib.gzip(urlset("https://example.org/b" => nil)))
    listing = reading.list

    assert_equal %w[/a /b], keys(listing)
    assert listing.complete
  end

  def test_a_robots_txt_that_names_a_sitemap_wrongly_does_no_harm
    serve("/robots.txt", "Sitemap: {{ site.url }}/sitemap.xml")
    serve("/sitemap.xml", urlset("https://example.org/a" => nil))
    listing = reading.list

    assert_equal [ %w[/a], true ], [ keys(listing), listing.complete ]
  end

  def test_nothing_is_gone_when_a_sitemap_is_missing_or_broken
    serve("/sitemap.xml", index("/one.xml", "/two.xml"))
    serve("/one.xml", urlset("https://example.org/a" => nil, "https://example.org/b" => nil).delete_suffix("</urlset>"))
    serve("/two.xml", urlset("https://example.org/c" => nil))
    broken = reading.list
    serve("/one.xml", status: 403)
    missing = reading.list

    assert_equal [ %w[/a /b /c], false ], [ keys(broken), broken.complete ]
    assert_equal [ %w[/c], false ], [ keys(missing), missing.complete ]
  end

  def test_nothing_is_gone_when_there_are_more_pages_than_one_reading_looks_at
    serve("/sitemap.xml", urlset("https://example.org/a" => nil, "https://example.org/b" => nil))
    listing = reading(most_pages: 1).list

    assert_equal [ %w[/a], false ], [ keys(listing), listing.complete ]
  end

  def test_a_sitemap_that_cannot_be_asked_for_now_is_not_a_site_without_one
    serve("/sitemap.xml", status: 503)

    assert_raises(Htmseek::Unavailable) { reading.list }
  end

  # robots.txt

  def test_pages_that_robots_txt_forbids_are_neither_listed_nor_asked
    serve("/robots.txt", "User-agent: *\nDisallow: /private")
    serve("/sitemap.xml", urlset("https://example.org/a" => nil, "https://example.org/private/b" => nil))
    serve("/a", status: 301, headers: { "Location" => "/private/b" })

    assert_equal %w[/a], keys(reading.list)
    assert_raises(Htmseek::Gone) { reading.fetch(entry("/private/b")) }
    assert_raises(Htmseek::Gone) { reading.fetch(entry("/a")) }
    assert_not_requested :get, "https://example.org/private/b"
  end

  def test_a_robots_txt_that_cannot_be_read_stops_the_reading
    [ { status: 500 }, { status: 301, headers: { "Location" => "https://www.example.org/robots.txt" } } ].each do |answer|
      serve("/robots.txt", **answer)

      assert_raises(Htmseek::Unavailable) { reading.list }
      assert_raises(Htmseek::Unavailable) { reading.fetch(entry("/a")) }
    end
  end

  def test_a_site_that_wants_a_very_long_wait_is_not_read
    serve("/robots.txt", "User-agent: *\nCrawl-delay: 3600")

    assert_match(/3600 seconds/, assert_raises(Htmseek::Unavailable) { reading.list }.message)
  end

  def test_the_longer_wait_counts
    serve("/robots.txt", "User-agent: *\nCrawl-delay: 9")
    slow = client(pause: 2)
    Site.new(HOME, slow).robots

    assert_in_delta 9, slow.pace.pause
  end

  # Links

  def test_links_are_followed_to_a_depth_and_documents_come_along
    serve("/", html("Home", "A garden.", links: %w[/a https://elsewhere.org/ /b.pdf]))
    serve("/a", html("A", "Ferns.", links: %w[/ /deep]))
    serve("/deep", html("Deep", "Moss."))
    near = reading(depth: 1).list
    far  = reading(depth: 2).list

    assert_equal [ %w[/ /a], false ], [ keys(near), near.complete ]
    assert_equal [ %w[/ /a /deep], true ], [ keys(far), far.complete ]
    assert_equal [ "A garden.", "Ferns.", "Moss." ], far.entries.map { it.document.text }
  end

  def test_following_links_stops_at_the_number_of_pages
    serve("/", html("Home", "A garden.", links: %w[/a /b]))
    serve("/a", html("A", "Ferns."))
    listing = reading(most_pages: 2).list

    assert_equal [ %w[/ /a], false ], [ keys(listing), listing.complete ]
    assert_not_requested :get, "https://example.org/b"
  end

  def test_a_link_to_a_page_that_is_gone_says_so
    serve("/", html("Home", "A garden.", links: %w[/gone]))
    listing = reading.list

    assert_equal [ [ "https://example.org/gone", true ] ], listing.entries.drop(1).map { [ it.key, it.gone ] }
    assert listing.complete
  end

  def test_what_is_no_page_of_the_site_does_not_make_a_reading_incomplete
    serve("/", html("Home", "A garden.", links: %w[/photo /elsewhere]))
    serve("/photo", "png", type: "image/png")
    serve("/elsewhere", status: 302, headers: { "Location" => "https://elsewhere.org/" })
    listing = reading.list

    assert_equal [ %w[/], true ], [ keys(listing), listing.complete ]
  end

  def test_a_page_that_fails_is_asked_once_and_says_why
    serve("/", html("Home", "A garden.", links: %w[/bad]))
    bad = serve("/bad", status: 500)
    source = reading
    listing = source.list

    refute listing.complete
    assert_match(/answered 500/, assert_raises(Trouble) { source.fetch(listing.entries.last) }.message)
    assert_requested bad, times: 1
  end

  def test_a_start_that_fails_is_the_whole_sites_matter
    assert_raises(Htmseek::Unavailable) { reading.list }
  end

  def test_one_page_under_several_addresses_is_listed_once_by_its_own
    own = %(<link rel="canonical" href="https://example.org/a">)
    serve("/", html("Home", "A garden.", links: %w[/a?view=print /a /old]))
    serve("/a?view=print", html("A", "Ferns.", head: own))
    serve("/a", html("A", "Ferns.", head: own))
    serve("/old", status: 301, headers: { "Location" => "/a" })

    assert_equal %w[/ /a], keys(reading.list)
  end

  def test_a_page_of_links_leads_on_but_is_not_kept
    serve("/", "<main><a href='/a'>All about ferns</a></main>")
    serve("/a", html("A", "Ferns."))

    assert_equal %w[/a], keys(reading.list)
    assert_raises(Htmseek::Gone) { reading.fetch(entry("/")) }
  end
end
