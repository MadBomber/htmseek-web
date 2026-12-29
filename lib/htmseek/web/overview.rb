# frozen_string_literal: true

module Htmseek
  module Web
    # Finds out whether a page only leads to others
    module Overview
      # More than this part of the words in links
      LINKED = 0.6

      # More than this part of the words in lists of links with a line on each
      LISTED = 0.7

      # So many teasers with linked headings
      TEASERS = 3

      module_function

      # @param part [Tree] as Content.of gave it
      def of?(part)
        return true if teasers(part) >= TEASERS

        root  = part.root
        words = root.count.letters
        linked(part).call(root) > words * LINKED || listed(part) > words * LISTED
      end

      # @return [Integer] articles whose heading is a link, or is in one
      def teasers(part)
        headings, links = [ ->(element) { %w[h1 h2 h3].include?(element.name) }, method(:link?) ].map { inside(part, it) }
        titles = (headings & links).select { %w[a h2 h3].include?(it.name) }.to_set
        found  = sums(part) { titles.include?(it) ? 1 : 0 }
        part.named("article").count { found.call(it).positive? }
      end

      # @param test [#call] element => Boolean
      # @return [Set<Tree::Element>] those for which it is true, and all that is in them
      def inside(part, test)
        part.elements.each_with_object(Set.new) do |element, found|
          found << element if found.include?(element.parent) || test.call(element)
        end
      end

      # @return [Integer] letters in items of lists that begin with a link, as a table of contents has them
      def listed(part)
        Content.outermost(part, part.root, %w[li tr]).select { begins_with_link?(part, it) }.sum { it.count.letters }
      end

      def begins_with_link?(part, item)
        link = part.within(item).find { link?(it) && !it["href"].start_with?("#") && it.words? }
        link && item.text.strip.start_with?(link.text.strip)
      end

      def link?(element) = element.name == "a" && !element["href"].nil?

      # @return [Proc] element => letters in the links in it
      def linked(page) = sums(page) { link?(it) ? it.count.letters : 0 }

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
