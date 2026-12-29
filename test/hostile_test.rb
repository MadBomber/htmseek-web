# frozen_string_literal: true

require_relative "web_case"

# Pages and sitemaps that are made to stop whoever reads them. While Nokogiri works,
# no other thread runs and no time limit counts, so each must be harmless by itself
class WebHostileTest < Minitest::Test
  include FakeWebsite

  Refused = Htmseek::Http::Refused

  # Ruby is some two times slower while the lines that run are noted, as when minitest-changed records its map
  SLOWER = defined?(Coverage) && Coverage.running? ? 3 : 1

  # Alone the slowest of these takes 0.6 s of its thread; what they guard against grows faster than the page. The room between is for
  # the other workers and programs, whose load reaches even a thread's own clock (shared caches, garbage of the process)
  LONGEST = 10

  # @yield something that must be done in this time of its own thread, however busy the computer is
  def assert_quick(what, seconds = LONGEST)
    clock  = -> { Process.clock_gettime(Process::CLOCK_THREAD_CPUTIME_ID) }
    before = clock.call
    yield

    assert_operator clock.call - before, :<, seconds * SLOWER, what
  end

  # @return [Object] what a page gives, or why it gives nothing
  def read(body)
    read = page(body)
    read.links
    read.document
  rescue Htmseek::Skip, Refused => e
    e
  end

  STYLED = ->(selector, body) { "<style>#{selector}{display:none}</style><main><p>Ferns.</p>#{body}</main>" }

  PAGES = {
    "siblings of siblings"         => -> { STYLED.call("b ~ b", "<b>x</b>" * 5_000) },
    "all in all in all"            => -> { STYLED.call("* * * *", "<b>x</b>" * 5_000) },
    "500 rules that count"         => -> { STYLED.call((1..500).map { "b:nth-child(#{it}n)" }.join(","), "<b>x</b>" * 5_000) },
    "50,000 rules"                 => -> { STYLED.call((1..50_000).map { ".a#{it}" }.join(","), "<b class='#{(1..200).map { "a#{it}" }.join(" ")}'>x</b>" * 1_000) },
    "16,000 items"                 => -> { "<ul>#{"<li>a fern" * 16_000}</ul>" },
    "16,000 rows"                  => -> { "<table>#{"<tr><td>a fern" * 16_000}</table>" },
    "16,000 articles"              => -> { "<article><h2>a</h2></article>" * 16_000 },
    "16,000 links"                 => -> { "<main>#{"<a href='/a'>a</a> " * 16_000}</main>" },
    "items in items"               => -> { ("<ul><li>a" * 150 + "</ul>" * 150) * 100 },
    "things around things"         => -> { ("<div class='share'>a" * 380 + "</div>" * 380) * 100 },
    "headings in links"            => -> { ("<div>" * 380) + "<h2><a href='/a'>a</a></h2>" * 20_000 },
    "30,000 dates"                 => -> { "<meta name=author content=A><main>#{"<div>May 28, 2024</div>" * 30_000}</main>" },
    "30,000 authors"               => -> { (1..30_000).map { "<a rel=author href='/#{it}'>A#{it}</a>" }.join.then { "<main><p>x</p>#{it}</main>" } },
    "a title of spaces"            => -> { "<title>#{" " * 1_000_000}</title><p>#{"| - " * 250_000}</p>" },
    "comments in a style"          => -> { "<main><p style='#{"/*" * 500_000}'>a</p></main>" },
    "words for robots"             => -> { "<meta name=robots content='#{"no" * 1_000_000}'><p>a</p>" },
    "a million elements"           => -> { "<br>" * 1_000_000 },
    "deep"                         => -> { "<div>" * 100_000 },
    "a million attributes"         => -> { "<p #{(1..100).map { "a#{it}=1" }.join(" ")}>a" * 5_000 },
    "deep data"                    => -> { "<script type='application/ld+json'>#{"[" * 500_000}</script><p>a</p>" },
    "a long address"               => -> { "<a href='/#{"../" * 300_000}'>a</a>" }
  }.freeze

  PAGES.each do |what, make|
    define_method("test_a_page_with_#{what.tr(" ,", "_")}") do
      body = make.call
      assert_quick(what) { read(body) }
    end
  end

  def test_a_page_with_too_many_parts_is_refused_and_a_large_one_is_not
    assert_match(/more than 200000 parts/, read("<br>" * 200_001).message)
    assert_equal 30_000, read("<main>#{"<p>a fern</p>" * 30_000}</main>").text.scan("fern").size
  end

  def test_a_page_that_takes_too_long_fails_alone
    error = assert_raises(Refused) { InTime.call("https://example.org/a?b=c", seconds: 0.05) { sleep(1) } }

    assert_match(%r{\Ahttps://example\.org/a takes more than}, error.message)
  end

  def test_only_so_many_links_of_a_page_are_followed_and_the_listing_says_so
    nothing_else
    serve("/", html("Home", "Ferns.", links: (1..2_001).map { "/a#{it}" } + [ "/#{"b" * 2_001}" ]))
    [ [ 2_000, 5, true ], [ 2_000, 5, true ] ].first.then do |links, _, more|
      home = client.get(HOME, Site::PAGE.with(robots: false)).then { Page.new(it) }

      assert_equal [ links, more ], [ home.links.size, home.more_links? ]
    end

    refute reading(depth: 1, most_pages: 3).list.complete
  end

  # A regular expression that Ruby can do in linear time cannot be made to take hours
  def test_no_regular_expression_is_at_the_mercy_of_a_page
    names = [ Htmseek::Web, Htmseek::Http ].flat_map { |place| [ place, *place.constants.map { place.const_get(it) }.grep(Module) ] }
    found = names.flat_map { |place| place.constants(false).map { place.const_get(it) } }.grep(Regexp)

    assert_operator found.size, :>=, 8
    found.each { assert Regexp.linear_time?(it), it.inspect }
  end

  # Sitemaps

  SITEMAPS = {
    "a million names" => [ "<urlset>#{"<url/>" * 1_000_000}</urlset>", false ],
    "a page of a million parts" => [ "<urlset><url>#{"<a/>" * 1_000_000}<loc>https://example.org/b</loc></url><url><loc>https://example.org/a</loc></url></urlset>", true ],
    "a word that stands for a billion others" => [
      "<!DOCTYPE u [<!ENTITY a \"aaaaaaaaaa\">#{("b".."j").map { "<!ENTITY #{it} \"#{"&#{(it.ord - 1).chr};" * 10}\">" }.join}]>" \
      "<urlset><url><loc>https://example.org/&j;</loc></url><url><loc>https://example.org/a</loc></url></urlset>", nil ],
    "a file of this server" => [ "<!DOCTYPE u [<!ENTITY a SYSTEM \"file:///etc/passwd\">]><urlset><url><loc>https://example.org/&a;</loc></url></urlset>", nil ],
    "a long address" => [ "<urlset><url><loc>https://example.org/#{"a/../" * 500_000}</loc></url><url><loc>https://example.org/a</loc></url></urlset>", true ]
  }.freeze

  def test_sitemaps
    SITEMAPS.each do |what, (body, complete)|
      nothing_else
      serve("/", html("Home", "Ferns."))
      serve("/sitemap.xml", body, type: "text/xml")
      listing = nil
      assert_quick(what) { listing = reading.list }

      assert_operator listing.entries.map(&:key).join.length, :<, 100, what
      assert_equal complete, listing.complete, what unless complete.nil? || listing.entries.map(&:key) == [ HOME ]
    end
  end
end
