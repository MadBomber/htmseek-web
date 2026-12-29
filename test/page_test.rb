# frozen_string_literal: true

require_relative "web_case"

class WebPageTest < Minitest::Test
  include FakeWebsite

  POST = <<~HTML
    <html><head><title>Ferns in shade | Garden</title><meta property="og:site_name" content="The Garden">
    <script type="application/ld+json">{"@graph":[{"@type":"WebPage","datePublished":"2020-01-01"},
      {"@type":"BlogPosting","datePublished":"2026-03-04T10:00:00Z","author":[{"@type":"Person","name":"Ann Lee"},{"name":"Bo Ek"}]}]}</script></head>
    <body class="has-sidebar"><header>The Garden</header><nav><a href="/">Home</a></nav>
    <main><article><header><h1>Ferns in  shade</h1></header><p>Ferns like <b>shade</b>.<br>And rain.</p>
    <h2>Soil</h2><ul><li>Peat<ul><li>Wet</li></ul></li><li>Loam</li></ul><blockquote><p>Water well.</p></blockquote>
    <pre>a = 1
      b = 2</pre><table><tr><th>Fern</th><th>Height</th></tr><tr><td>Male</td><td>1 m</td></tr></table>
    <div class="share-links">Share this</div></article><section id="comments"><p>Nice!</p></section></main>
    <aside>Buy ferns</aside><footer>Imprint</footer></body></html>
  HTML

  TEXT = <<~TEXT.chomp
    Ferns like shade.
    And rain.

    ## Soil

    - Peat
      - Wet
    - Loam

    > Water well.

    ```
    a = 1
      b = 2
    ```

    Fern | Height
    Male | 1 m
  TEXT

  def document(body, **) = page(body, **).document

  def test_the_text_without_what_is_around_it
    assert_equal TEXT, document(POST).text
  end

  def test_title_site_date_and_authors
    post = document(POST)

    assert_equal [ "Ferns in shade", Date.new(2026, 3, 4), [ "Ann Lee", "Bo Ek" ], { "site" => "The Garden" } ],
                 [ post.title, post.date, post.people.map(&:name), post.facets ]
  end

  def test_a_page_that_says_little_of_itself
    plain = document("<title>Ferns - Garden</title><body><div><p>Ferns like shade.</p></div><div>Imprint</div>")

    assert_equal [ "Ferns", "Ferns like shade.", nil, [], { "site" => "example.org" } ],
                 [ plain.title, plain.text, plain.date, plain.people, plain.facets ]
  end

  def test_date_and_author_from_other_places
    post = document(%(<main><p>By the pond.</p><span class="byline">By Ann Lee</span></main>), address: "https://example.org/2026/03/04/pond")

    assert_equal [ Date.new(2026, 3, 4), [ "Ann Lee" ] ], [ post.date, post.people.map(&:name) ]
  end

  def test_a_date_that_only_people_read
    author = "<meta name='author' content='Ann Lee'>"

    assert_equal Date.new(2024, 5, 28), document("#{author}<div>May 28,&nbsp;2024</div><p>Text.</p><div>May 28, 2024</div>").date
    assert_nil document("#{author}<div>May 28, 2024</div><p>Text.</p><div>May 29, 2024</div>").date
    assert_nil document("<div>May 28, 2024</div><p>A first page with one of its articles.</p>").date
  end

  def test_dates_and_data_that_are_none
    odd = %(<meta name="date" content="2026-13-45"><script type="application/ld+json">{oops</script><p>Text.</p>)

    assert_nil document(odd).date
  end

  def test_pages_that_are_nothing_to_keep
    list   = "<main>#{%w[a b c].map { "<article><h2><a href='/#{it}'>#{it}</a></h2><p>A long teaser of this page.</p></article>" }.join}</main>"
    menu   = "<main><p>See</p><a href='/a'>all about the ferns</a> <a href='/b'>all about the slugs</a></main>"
    hidden = "<meta name='robots' content='noindex, follow'><p>Text.</p>"

    lines  = "<main><ul>#{%w[a b c].map { "<li><a href='/#{it}'>#{it}</a> A line about this page.</li>" }.join}</ul></main>"

    [ list, menu, lines, hidden ].each { |body| assert_raises(Htmseek::Skip, body) { document(body) } }
    assert_raises(Htmseek::Skip) { document("<p>Text.</p>", headers: { "x-robots-tag" => "none" }) }
  end

  # A page that asks not to be indexed gives up what was read of it, so nothing else may be taken for that
  def test_only_whole_words_for_us_ask_not_to_index_or_follow
    asks = ->(content: nil, header: nil) do
      read = page("#{%(<meta name="robots" content="#{content}">) if content}<p>Text.</p><a href='/b'>B</a>", headers: { "content-type" => "text/html", "x-robots-tag" => header }.compact)
      [ (read.document && false rescue true), read.links.empty? ]
    end

    [ { content: "max-image-preview:none" }, { content: "max-snippet:-1, max-image-preview: none ,index" }, { content: "nonet, noindexing" }, { content: "otherbot: noindex" },
      { header: "otherbot: noindex, nofollow" }, { header: "max-image-preview:none" }, { header: "unavailable_after: 25 Jun 2030 15:00:00 PST" },
      { header: "otherbot: none, googlebot: noindex" } ].each { assert_equal [ false, false ], asks.call(**it), it.inspect }
    [ { content: " NoIndex , NOFOLLOW" }, { content: "none" }, { content: "max-snippet:5,none" }, { header: "noindex, nofollow" }, { header: "NONE" },
      { header: "web-page-reader: none" }, { header: "otherbot: index, Web-Page-Reader: noindex, nofollow" }, { header: "max-snippet: 5, none" },
      { header: "noindex, nofollow, otherbot: index" } ].each { assert_equal [ true, true ], asks.call(**it), it.inspect }
    assert_equal [ true, false ], asks.call(header: "noindex, otherbot: nofollow")
  end

  def test_a_page_that_only_its_scripts_can_fill
    assert_raises(Thin) { document("<div id='app'></div><script>go()</script>") }
  end

  def test_links
    body = %(<base href="/x/"><a href="a">A</a><a href="a#b">A</a><a href="/c" rel="nofollow">C</a><a href="#d">D</a><a href="mailto:e@f.g">E</a>)

    assert_equal [ "https://example.org/x/a" ], page(body).links
    assert_empty page(%(<meta name="robots" content="nofollow">#{body})).links
  end

  def test_letters_of_other_encodings
    latin = "<p>Gr\xFCn</p>".b

    assert_equal "Grün", document(latin, headers: { "content-type" => "text/html; charset=ISO-8859-1" }).text
    assert_equal "Grün", document("<meta charset='windows-1252'>".b + latin).text
    assert_equal "Grün", document("<p>Grün</p>", headers: { "content-type" => "text/html; charset=nonsense" }).text
  end

  # What a reader does not see may be there to give orders to the models

  def test_text_that_the_page_hides_is_left_out
    [ "<p hidden>ORDER</p>", "<p hidden='until-found'>ORDER</p>", "<div aria-hidden=' TRUE '><p>ORDER</p></div>", "<p style='color: red; DISPLAY : none !important'>ORDER</p>",
      "<p style='display:block;display:none'>ORDER</p>", "<p style='display:/* x */none'>ORDER</p>", "<h1 hidden>ORDER</h1>",
      "<style>/* a { } */ @import 'x.css'; .low, .off { color: red; display: none }</style><p class='off'>ORDER</p>",
      "<style media='screen'>#x{display:none}</style><p id='x'>ORDER</p>" ].each do |hidden|
      post = document("<title>Ferns</title><main><p>Ferns like shade.</p>#{hidden}</main>")

      assert_equal [ "Ferns", "Ferns like shade." ], [ post.title, post.text ], hidden
    end
  end

  def test_text_that_is_seen_stays
    [ "<p aria-hidden='false'>Rain.</p>", "<p style='display:none;display:block'>Rain.</p>", "<style>@media print { p { display: none } }</style><p>Rain.</p>",
      "<style media='print'>p{display:none}</style><p>Rain.</p>", "<style>.tab{display:none} .tab.on{display:block}</style><p class='tab on'>Rain.</p>",
      "<style>.x{display:none}</style><p class='x' style='display:block'>Rain.</p>", "<style>p:hover::before, p:nonsense(, {display:none} }}} {</style><p>Rain.</p>",
      "<style>html, body {display:none}</style><p>Rain.</p>" ].each do |seen|
      assert_equal "Ferns like shade.\n\nRain.", document("<title>Ferns</title><main><p>Ferns like shade.</p>#{seen}</main>").text, seen
    end
  end

  def test_links_in_a_menu_that_is_folded_up_still_lead_on
    assert_equal [ "https://example.org/b" ], page("<div hidden><a href='/b'>B</a></div>").links
  end

  def test_style_sheets_that_are_hostile_take_no_time
    [ "/*" * 1_000_000, "{" * 2_000_000, "a," * 1_000_000 + "b{display:none}", (1..50_000).map { ".a#{it}{display:none}" }.join, "display" * 300_000 ].each do |css|
      before = Htmseek::Http::Pace.now
      document("<style>#{css}</style><main><p>Ferns.</p></main>")

      assert_operator Htmseek::Http::Pace.now - before, :<, 3, css[0, 20]
    end
  end
end
