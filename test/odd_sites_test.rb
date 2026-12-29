# frozen_string_literal: true

require_relative "web_case"

# Whole sites that are odd or hostile, and what may count as gone
class WebOddSitesTest < Minitest::Test
  include FakeWebsite

  def setup    = nothing_else
  def teardown = WebMock.reset!

  def keys(listing) = listing.entries.map { it.key.delete_prefix("https://example.org") }
  def entry(path)   = Htmseek::Entry.new(key: "https://example.org#{path}")
  def doubtful(listing) = keys(listing.with(entries: listing.entries.select(&:doubt)))
  # Listed with a stamp and without a document: fetch says why nothing is taken
  def skipped(listing) = keys(listing.with(entries: listing.entries.select { it.stamp && !it.document && !it.doubt && !it.gone }))
  def index(*names) = "<sitemapindex>#{names.map { "<sitemap><loc>https://example.org#{it}</loc></sitemap>" }.join}</sitemapindex>"

  def test_a_page_that_cannot_be_parsed_is_that_page_s_matter
    deep = "<div>" * 600
    wide = "<p #{(1..600).map { "a#{it}=1" }.join(" ")}>"
    serve("/", html("Home", "A garden.", links: %w[/deep /wide /a]))
    serve("/deep", deep)
    serve("/wide", wide)
    serve("/a", html("A", "Ferns."))
    source  = reading
    listing = source.list

    assert_equal %w[/ /a /deep /wide], keys(listing).sort
    refute listing.complete
    assert_raises(Htmseek::Http::Refused) { source.fetch(entry("/deep")) }
    assert_raises(Htmseek::Http::Refused) { reading.fetch(entry("/wide")) }
  end

  def test_whatever_else_goes_wrong_with_a_page_is_that_page_s_matter
    serve("/", html("Home", "A garden.", links: %w[/odd /a]))
    serve("/odd", html("Odd", "Odd."))
    serve("/a", html("A", "Ferns."))
    source = reading
    listing = Byline.stub(:date, ->(_, address) { address.end_with?("/odd") ? raise(TypeError, "odd") : nil }) { source.list }

    assert_equal %w[/ /a /odd], keys(listing).sort
    assert_raises(TypeError) { source.fetch(entry("/odd")) }
  end

  def test_a_start_without_text_still_leads_on
    serve("/", "<body><div id=app></div><nav><a href='/a'>A</a></nav></body>")
    serve("/a", html("A", "Ferns."))
    listing = reading.list

    assert_equal [ %w[/ /a], [ "/" ], [], true ], [ keys(listing), skipped(listing), doubtful(listing), listing.complete ]
  end

  # Below the starting address only

  def test_only_what_is_below_the_starting_address_is_read
    serve("/sitemap.xml", urlset("#{HOME}blog" => nil, "#{HOME}blog/a" => nil, "#{HOME}blogs/b" => nil, "#{HOME}c" => nil, "#{HOME}blog/../d" => nil))
    [ "#{HOME}blog/", "#{HOME}blog", "#{HOME}blog/index.html" ].each { |where| assert_equal %w[/blog /blog/a], keys(reading(where:).list), where }
    serve("/sitemap.xml", status: 404)
    serve("/blog/", html("Blog", "All of it.", links: %w[/blog/a /c /blogs/b]))
    serve("/blog/a", html("A", "Ferns."))
    listing = reading(where: "#{HOME}blog/").list

    assert_equal [ %w[/blog/ /blog/a], true ], [ keys(listing), listing.complete ]
    assert_not_requested :get, "#{HOME}c"
  end

  def test_a_start_that_leads_out_of_its_own_path_says_where_to
    serve("/blog", status: 301, headers: { "Location" => "/en/blog" })

    assert_match(%r{https://example\.org/en/blog}, assert_raises(Htmseek::Unavailable) { reading(where: "#{HOME}blog").list }.message)
  end

  # What may count as gone

  def test_what_may_be_there_again_tomorrow_is_not_gone
    login = { status: 302, headers: { "Location" => "https://login.example.net/" } }
    serve("/", html("Home", "A garden.", links: %w[/a /b]))
    serve("/a", **login)
    serve("/b", "<div id=app></div>")
    listing = reading.list

    assert_equal [ %w[/ /a /b], %w[/a], %w[/b], false ], [ keys(listing), doubtful(listing), skipped(listing), listing.complete ]
    assert_raises(Htmseek::Http::Elsewhere) { reading.fetch(entry("/a")) }
    assert_raises(Thin) { reading.fetch(entry("/b")) }
  end

  def test_a_redirect_for_now_leaves_the_question_open_and_one_for_good_does_not
    { 302 => false, 307 => false, 301 => true, 308 => true }.each do |status, for_good|
      serve("/", html("Home", "A garden.", links: %w[/a]))
      serve("/a", status:, headers: { "Location" => "/login" })
      serve("/login", html("Login", "Who are you?"))
      listing = reading.list

      assert_equal [ for_good ? [] : %w[/a], for_good ], [ doubtful(listing), listing.complete ], status
      assert_equal %w[/ /login], keys(listing) - doubtful(listing), status
    end
  end

  def test_what_is_not_wanted_is_skipped_and_what_is_not_there_is_gone
    serve("/hidden", "<meta name=robots content=noindex><p>Text.</p>")
    serve("/photo", "png", type: "image/png")

    %w[/hidden /photo].each { |path| assert_raises(Htmseek::Skip, path) { reading.fetch(entry(path)) } }
    assert_raises(Htmseek::Gone) { reading.fetch(entry("/not-there")) }
  end

  def test_one_thin_page_does_not_keep_the_missing_ones_from_being_noticed
    serve("/", html("Home", "Ferns like shade. " * 20, links: %w[/thin]))
    serve("/thin", html("Thin", "Back soon.", links: %w[/below]))
    serve("/below", html("Below", "Slugs eat hostas. " * 20))
    source  = reading(least_letters: 250)
    listing = source.list
    thin    = listing.entries.find { !it.document }

    assert_equal [ %w[/ /thin /below], %w[/thin], [], true ], [ keys(listing), skipped(listing), doubtful(listing), listing.complete ]
    error = assert_raises(Htmseek::Skip) { source.fetch(thin) }
    assert_equal [ "#{HOME}thin has hardly any words", true ], [ error.message, error.keep? ], "what was read of it before stays"
  end

  def test_the_stamp_of_a_page_that_gives_nothing_is_another_when_the_reason_is
    serve("/", html("Home", "Ferns like shade. " * 20, links: %w[/thin]))
    stamps = [ html("Thin", "Back soon."), html("Thin", "Back soon, we hope."), html("Thin", "Back soon.", head: %(<meta name="robots" content="noindex">)) ].map do |body|
      serve("/thin", body)
      reading(least_letters: 250).list.entries.last.stamp
    end

    assert_equal stamps[0], stamps[1]
    refute_equal stamps[0], stamps[2]
  end

  def test_a_page_that_asks_not_to_be_indexed_gives_up_what_was_read_of_it
    serve("/", html("Home", "A garden.", links: %w[/a]))
    serve("/a", html("A", "Ferns.", head: %(<meta name="robots" content="noindex">)))
    source  = reading
    listing = source.list

    assert_equal [ %w[/a], true ], [ skipped(listing), listing.complete ]
    [ source, reading ].each { |one| refute_predicate assert_raises(Htmseek::Skip) { one.fetch(entry("/a")) }, :keep? }
  end

  # The core waits for a listing only as long as reading_minutes say, and stores nothing of a reading that took longer
  def test_following_links_stops_in_time_and_the_listing_says_so
    serve("/", html("Home", "A garden.", links: %w[/a /b]))
    serve("/a", html("A", "Ferns."))
    serve("/b", html("B", "Slugs."))
    site = Site.new(HOME, client)
    late, in_time = [ 0, 60 ].map { Crawl.new(site, depth: 3, least: 0, seconds: it).listing(most: 9) }

    assert_equal [ %w[/], false ], [ keys(late), late.complete ]
    assert_equal [ %w[/ /a /b], true ], [ keys(in_time), in_time.complete ]
    assert_equal 1_800, Crawl.stub(:new, ->(_, seconds:, **) { throw :seconds, seconds }) { catch(:seconds) { reading.list } }
    assert_equal 120, Crawl.stub(:new, ->(_, seconds:, **) { throw :seconds, seconds }) { catch(:seconds) { reading(reading_minutes: 4).list } }
  end

  # Review, point 5: what ends up in the record of a reading shows server and path only
  def test_no_doubt_and_no_reason_tells_a_secret_of_an_address
    serve("/blog/?key=s3cret", html("Blog", "All of it.", links: %w[/blog/a?token=s3cret /blog/b?token=s3cret /blog/c?token=s3cret]))
    serve("/blog/a?token=s3cret", status: 302, headers: { "Location" => "/blog/d?session=s3cret#key=s3cret" })
    serve("/blog/d?session=s3cret", html("D", "Ferns."))
    serve("/blog/b?token=s3cret", status: 301, headers: { "Location" => "/private?session=s3cret" })
    serve("/blog/c?token=s3cret", status: 500)
    source  = reading(where: "#{HOME}blog/?key=s3cret")
    listing = source.list
    reasons = listing.entries.filter_map(&:doubt) + listing.entries.reject(&:document).map { assert_raises(StandardError) { source.fetch(it) }.message }

    assert_equal 3, listing.entries.count(&:doubt)
    assert_match(%r{/blog/a leads to https://example.org/blog/d for now}, reasons.join("\n"))
    assert_match(%r{/private is not below https://example.org/blog/\.}, reasons.join("\n"))
    reasons.each { refute_match(/s3cret/, it) }
  end

  # A page that did not come may be the only one that leads to others
  def test_a_page_that_did_not_come_leaves_the_question_open
    serve("/", html("Home", "A garden.", links: %w[/blog]))
    serve("/blog", status: 500)
    listing = reading.list

    assert_equal [ %w[/blog], false ], [ doubtful(listing), listing.complete ]
  end

  def test_pages_that_all_name_the_first_page_as_their_own_are_kept
    own = %(<link rel="canonical" href="/">)
    serve("/", html("Home", "A garden.", links: %w[/a /b], head: own))
    serve("/a", html("A", "Ferns.", head: own))
    serve("/b", html("B", "Slugs.", head: own))

    assert_equal %w[/ /a /b], keys(reading.list)
  end

  def test_two_pages_that_name_each_other_are_not_both_lost
    serve("/", html("Home", "A garden.", links: %w[/a /b]))
    serve("/a", html("A", "Ferns.", head: %(<link rel="canonical" href="/b">)))
    serve("/b", html("A", "Ferns.", head: %(<link rel="canonical" href="/a">)))

    assert_equal %w[/ /a /b], keys(reading.list)
  end

  def test_a_page_with_hardly_any_words_is_not_kept
    serve("/", html("Home", "A garden.", links: %w[/a]))
    serve("/a", html("A", "Ferns like shade. " * 20))
    listing = reading(least_letters: 250).list

    # It may be a page that says "back soon", so nothing follows from it
    assert_equal [ %w[/], [], true ], [ skipped(listing), doubtful(listing), listing.complete ]
    assert_raises(Htmseek::Skip) { reading(least_letters: 250).fetch(entry("/")) }
  end

  def test_what_the_start_names_as_its_own_address_may_fail_alone
    serve("/", html("Home", "A garden.", head: %(<link rel="canonical" href="/bad">)))
    serve("/bad", status: 500)

    assert_equal %w[/ /bad], keys(reading.list)
  end

  # Sitemaps

  def test_all_sitemaps_together_have_a_size_too
    serve("/sitemap.xml", index(*(1..7).map { "/s#{it}.xml" }))
    (1..7).each { serve("/s#{it}.xml", urlset("#{HOME}p#{it}" => nil).sub("<url>", "<!--#{"x" * 9_000_000}--><url>")) }
    listing = reading.list

    assert_equal [ %w[/p1 /p2 /p3 /p4 /p5 /p6], false ], [ keys(listing), listing.complete ]
    assert_not_requested :get, "#{HOME}s7.xml"
  end

  def test_no_more_than_fifty_sitemaps_are_asked_and_the_rest_are_not_even_looked_at
    serve("/sitemap.xml", index(*(1..100_000).map { "/s#{it}.xml" }))
    (1..60).each { serve("/s#{it}.xml", urlset("#{HOME}p#{it}" => nil)) }
    before  = Htmseek::Http::Pace.now
    listing = reading.list

    assert_equal [ 49, false ], [ listing.entries.size, listing.complete ]
    assert_not_requested :get, "#{HOME}s50.xml"
    assert_operator Htmseek::Http::Pace.now - before, :<, 10
  end

  def test_a_sitemap_reads_no_files_and_does_not_swell
    lol = (1..9).map { |at| "<!ENTITY l#{at} \"#{"&l#{at - 1};" * 10}\">" }.join
    dtd = "<!DOCTYPE urlset [<!ENTITY file SYSTEM \"file:///etc/passwd\"><!ENTITY l0 \"lol\">#{lol}]>"
    serve("/sitemap.xml", "#{dtd}<urlset><url><loc>#{HOME}a</loc></url><url><loc>#{HOME}&file;</loc></url><url><loc>#{HOME}&l9;</loc></url></urlset>")
    before  = Htmseek::Http::Pace.now
    listing = reading.list

    assert_includes keys(listing), "/a"
    assert(keys(listing).all? { it.length < 5_000 && !it.include?("root") })
    assert_operator Htmseek::Http::Pace.now - before, :<, 2
  end

  def test_of_a_sitemap_that_is_too_large_the_first_part_is_read
    many = urlset((1..45_000).to_h { [ "#{HOME}#{"long-" * 40}name-#{it}", nil ] })
    assert_operator many.bytesize, :>, Sitemap::LARGEST
    { "/sitemap.xml" => many, "/packed.xml.gz" => Zlib.gzip(many) }.each do |path, body|
      serve("/robots.txt", "Sitemap: #{path}")
      serve(path, body)
      listing = reading(most_pages: 200_000).list

      refute listing.complete
      assert_operator listing.entries.size, :>, 30_000
      assert(listing.entries.all? { it.key.match?(/name-\d+\z/) })
    end
  end

  # robots.txt

  def test_of_a_large_robots_txt_the_first_part_counts
    serve("/robots.txt", "User-agent: *\nDisallow: /private\n#{"# much ado\n" * 60_000}Disallow: /")
    serve("/", html("Home", "A garden.", links: %w[/private]))

    assert_equal %w[/], keys(reading.list)
  end

  def test_a_wait_without_end_is_declined_in_words
    serve("/robots.txt", "User-agent: *\nCrawl-delay: 1e999")

    assert_match(/more than 60 seconds/, assert_raises(Htmseek::Unavailable) { reading.list }.message)
  end

  def test_one_reading_waits_for_two_hours_at_most
    site = ->(pause) { Htmseek::Http::Pace.forget && Site.new(HOME, client(pause:)).at_most(5_000) }

    assert_equal [ 5_000, 3_600, 120 ], [ 0, 2, 60 ].map(&site)
    serve("/robots.txt", "User-agent: *\nCrawl-delay: 30")

    assert_equal 240, site.call(2)
  end
end
