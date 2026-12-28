# frozen_string_literal: true

module Htmseek
  module Web
    # Writes a piece of a page as Markdown: paragraphs, headings, lists, quotes,
    # code and tables. Links keep their words only
    class Markdown
      BLOCKS = %w[address article aside blockquote body center dd details div dl dt fieldset figcaption figure footer form
                  h1 h2 h3 h4 h5 h6 header hr li main ol p pre section summary table tbody tfoot thead tr ul].freeze
      LISTS = %w[ul ol].freeze
      TIGHT = %i[list table].freeze # no empty line between two of these

      # @param node [Nokogiri::XML::Node]
      # @return [String]
      def self.of(node) = new.write(node)

      def initialize
        @blocks = [] # [ kind, text ]
        @line   = +""
        @depth  = 0
        @kind   = :text
      end

      # @return [String]
      def write(node)
        walk(node)
        finish
        @blocks.each_cons(2).map { |(kind, text), (following, _)| text + (kind == following && TIGHT.include?(kind) ? "\n" : "\n\n") }
               .push(@blocks.last&.last).join
      end

      private

      def walk(node)
        if node.text? then @line << node.text.gsub(/\s+/, " ")
        elsif node.element? then element(node)
        end
      end

      def element(node)
        case node.name
        when "br" then @line << "\n"
        when "pre" then alone(:text) { code(node) }
        when /\Ah([1-6])\z/ then alone(:text, "#{"#" * $1.to_i} ") { children(node) }
        when "li" then alone(:list, "#{"  " * [ @depth - 1, 0 ].max}- ") { children(node) }
        when "blockquote" then alone(:quote, "> ") { children(node) }
        when "tr" then alone(:table) { row(node) }
        when *LISTS then deeper(node)
        when *BLOCKS then block(node)
        else children(node)
        end
      end

      def children(node) = node.children.each { walk(it) }

      # Something that starts a line and ends one, in what it is in
      def block(node)
        finish
        children(node)
        finish
      end

      def deeper(node)
        @depth += 1
        block(node)
      ensure
        @depth -= 1
      end

      # A line of its own kind. The mark goes before the first line only, but in a quote before each
      def alone(kind, mark = "")
        finish
        before = [ @kind, @mark ]
        @kind = kind
        @mark = mark
        yield
        finish
      ensure
        @kind, @mark = before
      end

      def code(node)
        text = node.text.gsub(/\A\s*\n|\s+\z/, "")
        @blocks << [ :text, "```\n#{text}\n```" ] unless text.empty?
      end

      def row(node)
        @line << node.element_children.map { it.text.gsub(/\s+/, " ").strip }.reject(&:empty?).join(" | ")
      end

      # Closes the line that is being written
      def finish
        text = @line.split("\n").map { it.gsub(/[[:space:]]+/, " ").strip }.reject(&:empty?).join("\n")
        @line = +""
        return if text.empty?

        @blocks << [ @kind, "#{@mark}#{text}" ]
        @mark = "#{" " * @mark.length}" if @kind == :list && @mark
      end
    end
  end
end
