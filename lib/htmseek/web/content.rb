# frozen_string_literal: true

module Htmseek
  module Web
    # Finds what a page is about, and takes away what is around it
    module Content
      # Never part of the text
      NOISE = "script, style, noscript, template, svg, canvas, iframe, object, video, audio, form, button, input, select, textarea, dialog, nav, " \
              "body > header, body > footer, aside, [hidden], [aria-hidden=true], [role=navigation], [role=banner], [role=contentinfo], " \
              "[role=search], [role=complementary], [role=dialog]"

      # Classes and ids of what is around a text. The whole name counts, so that
      # "has-sidebar" on the page itself takes nothing away
      AROUND = /\A(?:(?:site|page|post|entry|main|article|global|blog|left|right|top|bottom|primary|secondary|wp-block)[-_]{1,2})?
                (?:nav|navbar|navigation|menu|sidebar|breadcrumbs?|pagination|pager|prev-next|footer|masthead|cookies?|cookie-(?:banner|notice|consent)|
                   share|sharing|sharedaddy|social|social-(?:links|icons|share)|related|related-posts|comments?|respond|newsletter|subscribe|
                   ads?|advert(?:isement)?|promo|skip-link|toc|table-of-contents|screen-reader-text|sr-only|visually-hidden|headerlink|anchor-link)
                (?:[-_](?:wrapper|container|area|list|section|block|links|inner))?\z/ix

      # More than this part of the words in links: a page that only leads to others
      LINKED = 0.6

      # More than this part of the words in lists of links with a line on each
      LISTED = 0.7

      # So many teasers with linked headings: a page that lists others
      TEASERS = 3

      module_function

      # @param page [Nokogiri::HTML5::Document]
      # @return [Nokogiri::XML::Node, nil] a copy of the part to read, cleaned; the page stays as it is
      def of(page)
        copy = page.dup
        copy.css(NOISE).each { it.unlink unless holds_text?(it) }
        part = place(copy) || densest(copy) || copy.at("body")
        part && clean(part)
      end

      # Some sites put the whole page into a form
      def holds_text?(node) = node.name == "form" && node.at("main, article, h1")

      # @return [Nokogiri::XML::Node, nil] where the page itself says its text is
      def place(page)
        part = %w([itemprop=articleBody] main [role=main]).lazy.filter_map { |css| page.css(css).find { words?(it) } }.first
        articles = (part || page).css("article").reject { it.ancestors("article").any? }
        article, second = articles
        article && !second && words?(article) ? article : part
      end

      # @return [Nokogiri::XML::Node, nil] what holds most of the paragraphs
      def densest(page)
        weights = Hash.new(0)
        page.css("p, pre, blockquote").each do |node|
          length = node.text.length - linked(node)
          near, far = node.ancestors.first(2)
          weights[near] += length
          weights[far] += length / 2 if far&.element?
        end
        node, weight = weights.max_by(&:last)
        node if weight.to_i.positive?
      end

      # Takes away what has the name of a thing around a text, unless it holds most of the words
      def clean(part)
        most = part.text.length / 2
        part.css("[class], [id]").each do |node|
          node.unlink if around?(node) && node.text.length <= most
        end
        part
      end

      def around?(node) = "#{node["class"]} #{node["id"]}".split.any? { it.match?(AROUND) }

      # @return [Boolean] whether a page only leads to other pages
      def index?(part)
        return true if part.css("article").count { it.at("h1 a[href], h2 a[href], h3 a[href], a[href] h2, a[href] h3") } >= TEASERS

        words = letters(part)
        linked(part) > words * LINKED || listed(part) > words * LISTED
      end

      # @return [Integer] letters in items of lists that begin with a link, as a table of contents has them
      def listed(part)
        part.css("li, tr").select { |item| item.ancestors("li, tr").none? && begins_with_link?(item) }.sum { letters(it) }
      end

      def begins_with_link?(item)
        link = item.css("a[href]:not([href^='#'])").find { words?(it) }
        link && item.text.strip.start_with?(link.text.strip)
      end

      def letters(node) = node.text.gsub(/[[:space:]]+/, " ").length

      # @return [Integer] letters in links
      def linked(node) = node.css("a[href]").sum { letters(it) }

      def words?(node) = !node.text.strip.empty?
    end
  end
end
