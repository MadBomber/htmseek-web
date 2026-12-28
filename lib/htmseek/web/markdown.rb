# frozen_string_literal: true

require "nokogiri"

module Htmseek
  module Web
    # Writes a piece of a page as Markdown: paragraphs, headings, lists, quotes,
    # code and tables. Links keep their words only
    class Markdown
      BLOCKS = %w[address article aside body center dd details div dl dt fieldset figcaption figure footer form
                  header hr main p section summary table tbody tfoot thead].freeze
      HEADINGS = (1..6).to_h { [ "h#{it}", "#{"#" * it} " ] }.freeze
      TIGHT    = %i[list table].freeze # no empty line between two of these

      # The kind of the lines that are being written, and what each begins with
      Form = Struct.new(:kind, :mark) do
        # @return [Array(Symbol, String)]
        def line(text)
          before = mark
          self.mark = " " * before.length if kind == :list # only the first line of an item has the dash
          [ kind, before + text ]
        end
      end

      # @param node [Nokogiri::XML::Node]
      # @return [String]
      def self.of(node) = new.write(node)

      def initialize
        @lines = [] # [ kind, text ]
        @open  = +""
        @depth = 0
        @form  = Form.new(:text, "")
      end

      # @return [String]
      def write(node)
        walk(node)
        finish
        @lines.chunk_while { |(kind, _), (following, _)| kind == following && TIGHT.include?(kind) }
              .map { |lines| lines.map(&:last).join("\n") }.join("\n\n")
      end

      private

      def walk(node)
        case node
        when Nokogiri::XML::Text then @open << node.text.gsub(/[[:space:]]+/, " ")
        when Nokogiri::XML::Element then element(node, node.name)
        end
      end

      def element(node, name)
        case name
        when "br" then @open << "\n"
        when "pre" then code(node.text)
        when "ul", "ol" then list(node)
        when "tr" then row(node.element_children)
        when *BLOCKS then block(node)
        else marked(node, name)
        end
      end

      # What begins with a mark; anything else is a part of its line
      def marked(node, name)
        form = form_of(name)
        form ? alone(form) { block(node) } : children(node)
      end

      # @return [Form, nil]
      def form_of(name)
        case name
        when *HEADINGS.keys then Form.new(:text, HEADINGS[name])
        when "li" then Form.new(:list, "#{"  " * [ @depth - 1, 0 ].max}- ")
        when "blockquote" then Form.new(:quote, "> ")
        end
      end

      def children(node) = node.children.each { walk(it) }

      # Something that starts a line and ends one
      def block(node)
        finish
        children(node)
        finish
      end

      def list(node)
        @depth += 1
        block(node)
      ensure
        @depth -= 1
      end

      # Writes lines of another kind for a while
      def alone(form)
        finish
        before = @form
        @form  = form
        yield
      ensure
        @form = before
      end

      def code(text)
        finish
        kept = text.gsub(/\A\s*\n|\s+\z/, "")
        @lines << [ :text, "```\n#{kept}\n```" ] unless kept.empty?
      end

      # @param cells [Nokogiri::XML::NodeSet]
      def row(cells)
        alone(Form.new(:table, "")) do
          @open << cells.map { it.text.gsub(/[[:space:]]+/, " ").strip }.reject(&:empty?).join(" | ")
          finish
        end
      end

      # Closes the line that is being written
      def finish
        text = @open.split("\n").map { it.gsub(/[[:space:]]+/, " ").strip }.reject(&:empty?).join("\n")
        @open = +""
        @lines << @form.line(text) unless text.empty?
      end
    end
  end
end
