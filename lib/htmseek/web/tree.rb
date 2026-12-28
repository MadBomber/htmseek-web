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
      # `at` is its place in the tree, `last` that of the last one in it, and `count` tells of its text
      Element = Struct.new(:name, :attributes, :parent, :children, :at, :last, :count) do
        # @param key [String] of an attribute
        # @return [String, nil]
        def [](key) = attributes[key]

        # Each is itself, however much another looks like it
        def ==(other) = equal?(other)
        def eql?(other) = equal?(other)
        def hash = __id__

        # @return [Array<String>] a few are enough: a page may name a million
        def classes = words_of("class")

        # @param key [String] of an attribute
        # @return [Array<String>]
        def words_of(key) = self[key].to_s[0, 1_000].split.first(20)

        def words? = count.solid.positive?

        # @return [Array<Element>]
        def elements = children.grep(Element)

        # @return [String]
        def text = children.map { it.is_a?(String) ? it : it.text }.join

        # @return [Range] the places of all that are in it
        def inside = (at + 1)..last

        # @param builder [Builder] gets it, and all that is in it
        # @yieldreturn [Boolean] whether an element in it is left out
        def copy(builder, &leave)
          builder.element(name, attributes) do
            children.each { it.is_a?(String) ? builder.text(it) : leave.call(it) || it.copy(builder, &leave) }
          end
        end
      end

      # What was written until now
      #
      # length  - letters
      # letters - the same with only one space between two words
      # solid   - pieces that are more than space
      # spaced  - whether the last one ended with a space
      Count = Struct.new(:length, :letters, :solid, :spaced) do
        def add(text)
          plain = text.gsub(/[[:space:]]+/, " ")
          self.length  += text.length
          self.letters += plain.length - (spaced && plain.start_with?(" ") ? 1 : 0)
          self.solid   += 1 unless plain == " "
          self.spaced   = plain.end_with?(" ")
        end

        # @return [Count] what was written since then
        def since(other) = Count.new(length - other.length, letters - other.letters, solid - other.solid)
      end

      # Makes a tree of what is opened, written and closed
      class Builder
        # Elements, texts and attributes. Of a longer page nothing is read
        MOST = 200_000

        def initialize
          @elements = []
          @open     = []
          @parts    = 0
          @count    = Count.new(0, 0, 0, false)
        end

        # @yield what is in it
        def element(name, attributes)
          take(1 + attributes.size)
          before  = @count.dup
          element = add(name, attributes)
          @open.push(element)
          yield
          @open.pop
          element.last  = @elements.size - 1
          element.count = @count.since(before)
        end

        # @param text [String]
        def text(text)
          return if text.empty?

          take(1)
          @open.last.children << text
          @count.add(text)
        end

        # @param above [Array<String>] see Tree
        # @return [Tree]
        def tree(above: []) = Tree.new(@elements, above:)

        private

        def take(more)
          @parts += more
          raise ArgumentError, "it has more than #{MOST} parts" if @parts > MOST
        end

        def add(name, attributes)
          parent  = @open.last
          element = Element.new(name, attributes, parent, [], @elements.size)
          parent&.children&.push(element)
          @elements << element
          element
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
            when Nokogiri::XML::Text then builder.text(child.text)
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

      # @return [Element]
      def root = elements.first

      # @return [Array<Element>] those that have attributes
      def marked = @marked ||= elements.reject { it.attributes.empty? }

      # @return [Array<Element>] those that are called so
      def named(name) = (@named ||= elements.group_by(&:name)).fetch(name, [])

      # @param element [Element]
      # @return [Array<Element>] all that are in it
      def within(element) = elements[element.inside]

      # @param place [Element] where to look; the root may be one itself
      # @yieldreturn [Boolean] whether it is one
      # @return [Array<Element>] those that are not in another such one
      def outermost(place = root)
        ended = -1
        (place == root ? elements : within(place)).select do |element|
          next if element.at <= ended || !yield(element)

          ended = element.last
          true
        end
      end

      # @param place [Element, nil]
      # @return [Array<String>] names of all that it is in
      def above(place)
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
      def without(place = root, &)
        builder = Builder.new
        place.copy(builder, &)
        builder.tree(above: above(place))
      end
    end
  end
end
