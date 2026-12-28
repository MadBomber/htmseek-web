# frozen_string_literal: true

require "nokogiri"

module Htmseek
  module Web
    # A page as plain Ruby: its elements in their order, each with its texts and other elements.
    #
    # A page may be made to stop whoever reads it. Nokogiri asks a page for a selector by XPath,
    # which can take hours, lets no other thread run and cannot be interrupted. So nothing is
    # asked of Nokogiri but to parse. All else goes over the elements once
    class Tree
      # An element. `at` is its place in the tree, `last` that of the last one in it
      #
      # length  - letters of its text
      # letters - the same with only one space between two words
      # solid   - pieces of its text that are more than space
      class Element
        attr_reader :name, :attributes, :parent, :children, :at
        attr_accessor :last, :length, :letters, :solid

        def initialize(name, attributes, parent, at)
          @name       = name
          @attributes = attributes
          @parent     = parent
          @at         = at
          @children   = []
        end

        # @return [String, nil]
        def [](key) = attributes[key]

        # @return [Array<String>] a few are enough: a page may name a million
        def classes = @classes ||= self["class"].to_s[0, 1_000].split.first(20)

        def words? = solid.positive?

        # @return [Array<Element>]
        def elements = children.grep(Element)

        # @return [String]
        def text = children.map { it.is_a?(String) ? it : it.text }.join
      end

      # Makes a tree of what is opened, written and closed
      class Builder
        # Elements, texts and attributes. Of a longer page nothing is read
        MOST = 200_000

        def initialize
          @elements = []
          @open     = []
          @parts    = 0
          @totals   = [ 0, 0, 0 ]
          @spaced   = false
        end

        # @yield what is in it
        def element(name, attributes)
          count(1 + attributes.size)
          before  = @totals.dup
          element = Element.new(name, attributes, @open.last, @elements.size)
          @open.last&.children&.push(element)
          @elements << element
          @open.push(element)
          yield
          @open.pop
          element.last = @elements.size - 1
          element.length, element.letters, element.solid = @totals.zip(before).map { |now, then_| now - then_ }
        end

        # @param text [String]
        def text(text)
          count(1)
          @open.last.children << text
          plain = text.gsub(/[[:space:]]+/, " ")
          @totals[0] += text.length
          @totals[1] += plain.length - (@spaced && plain.start_with?(" ") ? 1 : 0)
          @totals[2] += 1 unless plain == " "
          @spaced = plain.end_with?(" ")
        end

        # @return [Tree]
        def tree(above: []) = Tree.new(@elements, above:)

        private

        def count(more)
          @parts += more
          raise ArgumentError, "it has more than #{MOST} parts" if @parts > MOST
        end
      end

      # @param text [String] HTML
      # @return [Tree]
      # @raise [ArgumentError] when it is nested too deeply, or has too many parts
      def self.read(text)
        builder = Builder.new
        copy(Nokogiri::HTML5(text).root, builder)
        builder.tree
      end

      # @param node [Nokogiri::XML::Element]
      def self.copy(node, builder)
        builder.element(node.name, node.attribute_nodes.to_h { [ it.name, it.value ] }) do
          child = node.child
          while child
            case child
            when Nokogiri::XML::Text then builder.text(child.text) unless child.text.empty?
            when Nokogiri::XML::Element then copy(child, builder) unless child.name == "svg"
            end
            child = child.next
          end
        end
      end
      private_class_method :copy

      # @return [Array<Element>] in their order, the root first
      attr_reader :elements

      # @param above [Array<String>] names of what the root was in, when it is a part of a page
      def initialize(elements, above: [])
        @elements = elements
        @above    = above
      end

      # @return [Array<Element>] those that have attributes
      def marked = @marked ||= elements.reject { it.attributes.empty? }

      # @return [Element]
      def root = elements.first

      # @param element [Element]
      # @return [Array<Element>] all that are in it
      def within(element) = elements[(element.at + 1)..element.last]

      # @return [Element, nil] the first one that is called so, and for which the block is true
      def first(name) = elements.find { it.name == name && (!block_given? || yield(it)) }

      # @param place [Element] where to look
      # @yieldreturn [Boolean] whether it is one
      # @return [Array<Element>] those that are not in another such one
      def outermost(place = nil)
        place ||= root
        at    = place.at + (place == root ? 0 : 1)
        found = []
        while at <= place.last
          element = elements[at]
          if yield(element)
            found << element
            at = element.last
          end
          at += 1
        end
        found
      end

      # @param place [Element, nil] nil: the root
      # @return [Array<String>] names of all that it is in
      def above(place = nil)
        names = @above.dup
        while (place = place&.parent)
          names << place.name
        end
        names
      end

      # @param place [Element] what becomes the root
      # @yieldparam element [Element]
      # @yieldreturn [Boolean] whether it is left out, with all that is in it. The root stays
      # @return [Tree] another one
      def without(place = root, &leave)
        builder = Builder.new
        keep(place, builder, &leave)
        builder.tree(above: above(place))
      end

      private

      def keep(element, builder, &leave)
        builder.element(element.name, element.attributes) do
          element.children.each do |child|
            if child.is_a?(String) then builder.text(child)
            elsif !leave.call(child) then keep(child, builder, &leave)
            end
          end
        end
      end
    end
  end
end
