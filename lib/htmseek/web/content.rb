# frozen_string_literal: true

module Htmseek
  module Web
    # Finds what a page is about, and takes away what is around it
    module Content
      # Never part of the text
      NOISE = %w[script style noscript template canvas iframe object video audio form button input select textarea dialog nav aside].to_set.freeze
      ROLES = %w[navigation banner contentinfo search complementary dialog].to_set.freeze
      HEADS = %w[h1 h2 h3].freeze

      # Classes and ids of what is around a text. The whole name counts, so that
      # "has-sidebar" on the page itself takes nothing away
      AROUND = /\A(?:(?:site|page|post|entry|main|article|global|blog|left|right|top|bottom|primary|secondary|wp-block)[-_][-_]?)?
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

      # @param page [Tree]
      # @return [Tree, nil] the part to read, cleaned; the page stays as it is
      def of(page)
        kept = page.without(&noise(page))
        part = place(kept) || densest(kept) || kept.first("body")
        part && clean(kept, part)
      end

      # Some sites put the whole page into a form
      #
      # @param page [Tree]
      # @return [Proc] says of an element whether it is never part of the text
      def noise(page)
        whole = Set.new.compare_by_identity
        page.elements.each do |element|
          next unless %w[main article h1].include?(element.name)

          element = element.parent while element && whole.add?(element)
        end
        ->(element) { noise?(element) && !(element.name == "form" && whole.include?(element)) }
      end

      def noise?(element)
        name = element.name
        NOISE.include?(name) || ROLES.include?(element["role"]) || (%w[header footer].include?(name) && element.parent.name == "body")
      end

      # @return [Tree::Element, nil] where the page itself says its text is
      def place(page)
        marks = [ ->(element) { element["itemprop"] == "articleBody" }, ->(element) { element.name == "main" }, ->(element) { element["role"] == "main" } ]
        part  = marks.lazy.filter_map { |mark| page.elements.find { mark.call(it) && it.words? } }.first
        article, second = outermost(page, part || page.root, %w[article])
        article && !second && article.words? ? article : part
      end

      # @param names [Array<String>] of elements
      # @return [Array<Tree::Element>] those in a part of the page that are in no other such one
      def outermost(page, part, names)
        return [] if [ part.name, *page.above(part) ].intersect?(names)

        page.outermost(part) { names.include?(it.name) }
      end

      # @return [Tree::Element, nil] what holds most of the paragraphs
      def densest(page)
        weights = Hash.new(0).compare_by_identity
        linked  = links(page)
        page.elements.each do |element|
          next unless %w[p pre blockquote].include?(element.name)

          length = element.length - linked.call(element)
          near   = element.parent
          far    = near.parent
          weights[near] += length
          weights[far] += length / 2 if far
        end
        element, weight = weights.max_by(&:last)
        element if weight.to_i.positive?
      end

      # Takes away what has the name of a thing around a text, unless it holds most of the words
      #
      # @return [Tree]
      def clean(page, part)
        most = part.length / 2
        page.without(part) { it.length <= most && around?(it) }
      end

      def around?(element) = [ *element.classes, *element["id"].to_s[0, 1_000].split.first(20) ].any? { it.match?(AROUND) }

      # @param part [Tree] as .of gave it
      # @return [Boolean] whether a page only leads to other pages
      def index?(part)
        return true if teasers(part) >= TEASERS

        words = part.root.letters
        links(part).call(part.root) > words * LINKED || listed(part) > words * LISTED
      end

      # @return [Integer] articles whose heading is a link, or is in one
      def teasers(part)
        headed = inside(part) { HEADS.include?(it.name) }
        linked = inside(part) { link?(it) }
        titles = sums(part) { headed.include?(it) && linked.include?(it) && (link?(it) || HEADS.last(2).include?(it.name)) ? 1 : 0 }
        part.elements.count { it.name == "article" && titles.call(it).positive? }
      end

      # @yieldparam element [Tree::Element]
      # @yieldreturn [Boolean]
      # @return [Set<Tree::Element>] those for which it is true, and all that is in them
      def inside(page)
        page.elements.each_with_object(Set.new.compare_by_identity) do |element, found|
          found << element if found.include?(element.parent) || yield(element)
        end
      end

      # @return [Integer] letters in items of lists that begin with a link, as a table of contents has them
      def listed(part)
        outermost(part, part.root, %w[li tr]).select { begins_with_link?(part, it) }.sum(&:letters)
      end

      def begins_with_link?(part, item)
        link = part.within(item).find { link?(it) && !it["href"].start_with?("#") && it.words? }
        link && item.text.strip.start_with?(link.text.strip)
      end

      def link?(element) = element.name == "a" && !element["href"].nil?

      # @return [Proc] element => letters in the links in it
      def links(page) = sums(page) { link?(it) ? it.letters : 0 }

      # @param page [Tree]
      # @yieldparam element [Tree::Element]
      # @yieldreturn [Integer]
      # @return [Proc] element => the sum of that over all that is in it
      def sums(page)
        totals = [ 0 ]
        page.elements.each { totals << (totals.last + yield(it)) }
        ->(element) { totals[element.last + 1] - totals[element.at + 1] }
      end
    end
  end
end
