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

    [ list, menu, lines, hidden ].each { |body| assert_raises(NoDocument, body) { document(body) } }
    assert_raises(NoDocument) { document("<p>Text.</p>", headers: { "x-robots-tag" => "none" }) }
  end

  def test_a_page_that_only_its_scripts_can_fill
    assert_raises(Refused) { document("<div id='app'></div><script>go()</script>") }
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
end
