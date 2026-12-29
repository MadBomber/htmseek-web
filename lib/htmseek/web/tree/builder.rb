# frozen_string_literal: true

module Htmseek
  module Web
    class Tree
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
    end
  end
end
