# frozen_string_literal: true

module Htmseek
  module Web
    # Finds what a page is about, and takes away what is around it
    module Content
      # Never part of the text
      NOISE = %w[script style noscript template canvas iframe object video audio form button input select textarea dialog nav aside].to_set.freeze
      ROLES = %w[navigation banner contentinfo search complementary dialog].to_set.freeze

      # Classes and ids of what is around a text. The whole name counts, so that
      # "has-sidebar" on the page itself takes nothing away
      AROUND = /\A(?:(?:site|page|post|entry|main|article|global|blog|left|right|top|bottom|primary|secondary|wp-block)[-_][-_]?)?
                (?:nav|navbar|navigation|menu|sidebar|breadcrumbs?|pagination|pager|prev-next|footer|masthead|cookies?|cookie-(?:banner|notice|consent)|
                   share|sharing|sharedaddy|social|social-(?:links|icons|share)|related|related-posts|comments?|respond|newsletter|subscribe|
                   ads?|advert(?:isement)?|promo|skip-link|toc|table-of-contents|screen-reader-text|sr-only|visually-hidden|headerlink|anchor-link)
                (?:[-_](?:wrapper|container|area|list|section|block|links|inner))?\z/ix

      module_function

      # @param page [Tree]
      # @return [Tree, nil] the part to read, cleaned; the page stays as it is
      def of(page)
        kept = page.without(&noise(page))
        part = place(kept) || densest(kept) || kept.named("body").first
        part && clean(kept, part)
      end

      # Some sites put the whole page into a form
      #
      # @param page [Tree]
      # @return [Proc] says of an element whether it is never part of the text
      def noise(page)
        whole = Set.new
        %w[main article h1].flat_map { page.named(it) }.each do |element|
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
        linked  = Overview.linked(page)
        weights = Hash.new(0)
        %w[p pre blockquote].flat_map { page.named(it) }.each do |element|
          weigh(weights, element.parent, element.count.length - linked.call(element))
        end
        element, weight = weights.max_by(&:last)
        element if weight.to_i.positive?
      end

      def weigh(weights, near, length)
        far = near.parent
        weights[near] += length
        weights[far] += length / 2 if far
      end

      # Takes away what has the name of a thing around a text, unless it holds most of the words
      #
      # @return [Tree]
      def clean(page, part)
        most = part.count.length / 2
        page.without(part) { it.count.length <= most && around?(it) }
      end

      def around?(element) = %w[class id].any? { |key| element.words_of(key).any? { it.match?(AROUND) } }
    end
  end
end
