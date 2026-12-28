# frozen_string_literal: true

require_relative "web_case"

class WebClientTest < Minitest::Test
  include FakeWebsite

  A = "https://example.org/a"

  def teardown = WebMock.reset!

  WANT = Htmseek::Web::Want.new(largest: 100, types: [ "text/html" ], cut: false)

  def get(client = self.client) = client.get(A, WANT)

  def test_it_says_what_it_is_and_nothing_of_who_runs_it
    asked = serve("/a", "hello").with(headers: { "User-Agent" => "web-page-reader/1.0" })

    assert_equal "hello", get.body
    assert_requested asked
  end

  def test_what_an_answer_means
    { 404 => Htmseek::Gone, 410 => Htmseek::Gone, 429 => Htmseek::Unavailable, 403 => Refused, 500 => Trouble, 503 => Trouble }.each do |status, error|
      serve("/a", status:)

      assert_raises(error, status.to_s) { get }
    end
  end

  def test_what_is_no_page_is_refused
    serve("/a", "%PDF", type: "application/pdf")

    assert_match(/of the type application\/pdf/, assert_raises(NoDocument) { get }.message)
  end

  def test_what_is_too_large_is_refused
    serve("/a", "a" * 101)

    assert_match(/too large/, assert_raises(Refused) { get }.message)
  end

  def test_one_trouble_is_the_pages_three_in_a_row_are_the_servers
    stub_request(:get, A).to_timeout
    one = client

    2.times { assert_raises(Trouble) { get(one) } }
    assert_raises(Htmseek::Unavailable) { get(one) }
  end

  def test_an_answer_between_troubles_starts_the_count_again
    stub_request(:get, A).to_timeout.times(2).then.to_return(status: 404).then.to_timeout
    one = client

    [ Trouble, Trouble, Htmseek::Gone, Trouble ].each { |error| assert_raises(error) { get(one) } }
  end

  def test_redirects_on_the_same_server_are_followed_and_shown_first
    serve("/a", status: 301, headers: { "Location" => "/b" })
    serve("/b", "there")
    seen = []

    assert_equal [ "https://example.org/b", "there" ], client.get(A, WANT) { seen << it }.then { [ it.address, it.body ] }
    assert_equal [ "https://example.org/b" ], seen
  end

  def test_redirects_to_another_server_are_not
    serve("/a", status: 302, headers: { "Location" => "https://www.example.org/a" })

    assert_match(/another server, https:\/\/www\.example\.org\/a/, assert_raises(Unsure) { get }.message)
  end

  def test_redirects_without_end_are_given_up
    turn = serve("/a", status: 302, headers: { "Location" => "/a" })

    assert_raises(Refused) { get }
    assert_requested turn, times: 6
  end

  def test_a_name_that_leads_into_the_own_network_is_not_asked
    inside = Htmseek::Web::Client.new(pause: 0, look_up: ->(_host) { [ "93.184.216.34", "10.0.0.1" ] })

    assert_match(/not on the public internet/, assert_raises(Refused) { get(inside) }.message)
  end

  def test_it_waits_between_requests_and_not_before_the_first
    serve("/a", "hello")
    slow = client(pause: 5)
    waits = []
    slow.pace.define_singleton_method(:sleep) { |seconds| waits << seconds }
    3.times { get(slow) }

    assert_equal 2, waits.size
    waits.each { assert_in_delta 5, it, 0.5 }
  end
end
