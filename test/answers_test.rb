# frozen_string_literal: true

require_relative "web_case"

# What a server may answer that is odd or hostile, read as Net::HTTP reads it, but from a String
class WebAnswersTest < Minitest::Test
  include FakeWebsite

  A = "https://example.org/a"

  def teardown = WebMock.reset!

  # @param raw [String] an answer as it comes over the wire
  # @return [Reply]
  def take(raw, want = Want.new(largest: 1_000, types: nil, cut: false))
    socket   = Net::BufferedIO.new(StringIO.new(raw.b))
    response = Net::HTTPResponse.read_new(socket)
    response.decode_content = true
    response.reading_body(socket, true) { return want.take(A, response) }
  end

  def answer(body, *headers) = [ "HTTP/1.1 200 OK", "Content-Length: #{body.bytesize}", *headers, "", "" ].join("\r\n").b + body.b

  # An answer that comes in parts, and counts those that were taken
  def in_parts(part, count)
    taken = 0
    body  = ->(&block) { count.times { (taken += 1) && block.call(part) } }
    response = Object.new
    response.define_singleton_method(:code) { "200" }
    response.define_singleton_method(:each_header) { {}.each }
    response.define_singleton_method(:read_body) { |&block| body.call(&block) }
    [ response, -> { taken } ]
  end

  def test_reading_stops_as_soon_as_it_is_too_much
    response, taken = in_parts("a" * 100, 1_000)
    assert_raises(Refused) { Want.new(largest: 250, types: nil, cut: false).take(A, response) }
    assert_equal 3, taken.call
    response, taken = in_parts("a" * 100, 1_000)

    assert_equal 250, Want.new(largest: 250, types: nil, cut: true).take(A, response).body.bytesize
    assert_equal 3, taken.call
  end

  def test_the_size_is_that_of_the_unpacked_page
    packed = Zlib.gzip("a" * 1_000_000)

    assert_operator packed.bytesize, :<, 2_000
    assert_match(/too large/, assert_raises(Refused) { take(answer(packed, "Content-Encoding: gzip"), Want.new(largest: 5_000, types: nil, cut: false)) }.message)
  end

  def test_a_length_that_is_none_is_trouble
    assert_raises(Net::HTTPHeaderSyntaxError) { take("HTTP/1.1 200 OK\r\nContent-Length: many\r\n\r\nhello") }
    stub_request(:get, A).to_raise(Net::HTTPHeaderSyntaxError)

    assert_raises(Trouble) { client.get(A, Site::PAGE) }
  end

  def test_headers_in_odd_letters
    reply = take(answer("<p>Text.</p>", "X-Robots-Tag: \xFF n\xF6index", "Content-Type: text/html; charset=utf-8").b)
    page  = Page.new(reply.with(body: %(<meta name="robots" content="nur für uns"><p>Text.</p>).b))

    assert_equal "Text.", page.document.text
  end

  def test_one_answer_has_a_time_from_its_first_byte_to_its_last
    slow = Client.new(pause: 0, look_up: FakeWebsite::PUBLIC, longest: 0.05)
    stub_request(:get, A).to_return { sleep(1) && {} }
    before = Pace.now

    assert_raises(Trouble) { slow.get(A, Site::PAGE) }
    assert_operator Pace.now - before, :<, 0.8
  end

  def test_redirects_out_of_the_web_or_into_the_own_network
    [ "file:///etc/passwd", "http://169.254.169.254/latest/meta-data/", "gopher://example.org/", "//localhost/" ].each do |to|
      serve("/a", status: 302, headers: { "Location" => to })

      assert_raises(Refused, to) { client.get(A, Site::PAGE) }
    end
  end

  def test_it_waits_across_a_redirect_too
    serve("/a", status: 301, headers: { "Location" => "/b" })
    serve("/b", "there")
    slow = client(pause: 5)
    waits = []
    slow.pace.define_singleton_method(:sleep) { |seconds| waits << seconds }
    slow.get(A, Site::PAGE)

    assert_equal 1, waits.size
  end

  def test_the_connection_goes_to_the_number_that_was_looked_at
    asked = []
    given = nil
    servers = Servers.new(->(host) { (asked << host) && [ "93.184.216.34" ] })
    Net::HTTP.stub(:start, ->(*where, **how) { given = [ where, how ] }) { 2.times { servers.connect("example.org") } }
    where, how = given

    assert_equal [ "example.org", 443, nil ], where.first(3)
    assert_equal [ "93.184.216.34", true ], how.values_at(:ipaddr, :use_ssl)
    assert_equal [ "example.org" ], asked
  end
end
