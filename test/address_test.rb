# frozen_string_literal: true

require_relative "web_case"

class WebAddressTest < Minitest::Test
  Address = Htmseek::Web::Address

  def test_one_spelling_for_each_page
    { "HTTPS://Example.ORG" => "https://example.org/", "http://example.org/a#b" => "https://example.org/a",
      "https://example.org:443/a?utm_source=x&id=3&fbclid=9" => "https://example.org/a?id=3",
      "https://example.org/é b" => "https://example.org/%C3%A9%20b", "https://example.org/%c3%a9/%7Ea" => "https://example.org/%C3%A9/~a",
      "https://example.org/a/../b/./c" => "https://example.org/b/c", "https://example.org/a/%2e%2E/../../b/.." => "https://example.org/",
      "https://example.org/a%2Fb?q=%c3%a9" => "https://example.org/a%2Fb?q=%C3%A9" }.each { |given, tidy| assert_equal tidy, Address.tidy(given) }
  end

  def test_an_address_in_a_page_is_read_from_there
    assert_equal "https://example.org/a/c", Address.tidy("c", "https://example.org/a/b")
    assert_equal "https://example.org/c", Address.tidy("/c", "https://example.org/a/b")
    assert_nil Address.tidy("mailto:somebody@example.org", "https://example.org/")
    assert_nil Address.tidy("https://[broken", "https://example.org/")
  end

  def test_a_starting_address_that_may_be_asked
    [ "https://example.org", "https://example.org/blog/", " https://example.org/a.html " ].each { assert_empty Address.problems(it), it }
  end

  def test_a_starting_address_that_may_not
    [ "", nil, "example.org", "http://example.org/", "https://localhost/", "https://127.0.0.1/", "https://[::1]/", "https://nas.local/",
      "https://nas/", "https://a:b@example.org/", "https://example.org:8443/", "https://example.org/a.pdf" ].each do |where|
      assert_equal 1, Address.problems(where).size, where.inspect
    end
  end

  def test_an_intranet_may_be_attached_only_where_the_setting_says_so
    inside = [ "https://nas/", "https://nas.local/", "https://wiki.intranet/a" ]
    never  = [ "https://localhost/", "https://my.localhost/", "https://127.0.0.1/", "https://[::1]/", "https://10.0.0.1/" ]
    Htmseek::Http.stub(:intranet?, true) do
      inside.each { assert_empty Address.problems(it), it }
      never.each { refute_empty Address.problems(it), it }
    end
    inside.each { refute_empty Address.problems(it), it }
  end

  def test_two_spellings_are_one_place
    source = Htmseek::Web::Source

    assert_equal source.place("https://example.org"), source.place(" https://EXAMPLE.org/#top ")
    refute_equal source.place("https://example.org/a"), source.place("https://example.org/b")
  end
end
