# frozen_string_literal: true

module Htmseek
  module Web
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
    end
  end
end
