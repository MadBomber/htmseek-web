# frozen_string_literal: true

require_relative "web_case"

class WebRobotsTest < Minitest::Test
  def robots(text) = Htmseek::Web::Robots.new(text, agent: "web-page-reader")

  def at(path) = "https://example.org#{path}"

  def test_nothing_said_allows_everything
    assert robots("").allowed?(at("/a"))
    assert robots("User-agent: *\nDisallow:\n").allowed?(at("/a"))
  end

  def test_the_longest_rule_counts_and_allow_wins_a_tie
    rules = robots("User-agent: *\nDisallow: /a\nAllow: /a/b\nDisallow: /c\nAllow: /c")

    refute rules.allowed?(at("/a/x"))
    assert rules.allowed?(at("/a/b/c"))
    assert rules.allowed?(at("/c"))
  end

  def test_stars_and_the_end
    rules = robots("User-agent: *\nDisallow: /*?s=\nDisallow: /*.php$")

    refute rules.allowed?(at("/find?s=fern"))
    refute rules.allowed?(at("/a.php"))
    assert rules.allowed?(at("/a.php/b"))
  end

  def test_the_group_with_its_own_name_counts_alone
    rules = robots("User-agent: *\nDisallow: /\n\nUser-agent: other\nUser-agent: Web-Page-Reader\nDisallow: /private # keep out\nCrawl-delay: 7")

    assert rules.allowed?(at("/a"))
    refute rules.allowed?(at("/private/a"))
    assert_in_delta 7.0, rules.delay
  end

  def test_sitemaps_are_named_outside_of_groups
    rules = robots("Sitemap: https://example.org/s.xml\r\nUser-agent: *\r\nDisallow: /x\r\n")

    assert_equal [ "https://example.org/s.xml" ], rules.sitemaps
    refute rules.allowed?(at("/x"))
  end

  def test_one_path_has_one_spelling_in_rules_and_addresses
    rules = robots("User-agent: *\nDisallow: /é\nDisallow: /%c3%bc\nDisallow: /private\nDisallow: /x/./y\nDisallow: /.")
    tidy  = ->(path) { Htmseek::Web::Address.tidy(at(path)) }

    [ "/%C3%A9", "/%c3%a9/a", "/ü", "/a/../private/x", "/%70rivate", "/x/y", "/.git" ].each { |path| refute rules.allowed?(tidy.call(path)), path }
    assert rules.allowed?(tidy.call("/a"))
  end

  def test_its_name_may_have_a_version
    refute robots("User-agent: web-page-reader/1.0\nDisallow: /a").allowed?(at("/a"))
  end
end
