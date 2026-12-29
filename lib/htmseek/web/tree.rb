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
