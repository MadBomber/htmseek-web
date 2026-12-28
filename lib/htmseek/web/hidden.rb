# frozen_string_literal: true

require "nokogiri"

module Htmseek
  module Web
    # Takes out of a page what its readers do not see, as far as the page itself says so:
    # text that only machines find may be meant to give orders to them
    module Hidden
      # What a style says of being seen. The last one counts
      DISPLAY = /(?:\A|;)\s*display\s*:\s*([\w-]+)/i

      # Of the page's own style sheets: letters read, and rules tried on the page
      LONGEST = 200_000
      MOST    = 500

      module_function

      # @param page [Nokogiri::HTML5::Document]
      # @return [Nokogiri::HTML5::Document] a copy; the page stays as it is
      def without(page)
        copy = page.dup
        [ *marked(copy), *styled(copy) ].each { it.unlink unless %w[html body].include?(it.name) }
        copy
      end

      # What says so by itself
      def marked(page)
        page.css("[hidden], [aria-hidden], [style]").select do |node|
          node.key?("hidden") || node["aria-hidden"].to_s.strip.casecmp?("true") || display(node["style"]) == "none"
        end
      end

      # What a rule of the page hides, and neither another rule nor its own style shows
      def styled(page)
        hiding, showing = rules(sheet(page)).first(MOST).partition { |_, display| display == "none" }
        return [] if hiding.empty?

        hidden, shown = [ hiding, showing ].map { found(page, it) }
        (hidden - shown).reject { display(it["style"]) }
      end

      # @param style [String, nil] such as "color: red; display: none"
      # @return [String, nil]
      def display(style) = style.to_s.gsub(%r{/\*[^*]*\*/}, "").scan(DISPLAY).last&.first&.downcase

      # @return [String] the style sheets that count on a screen
      def sheet(page)
        page.css("style").select { it["media"].to_s.match?(/\A\s*(?:all|screen)?\s*\z/i) }.map(&:text).join("\n")[0, LONGEST].gsub(%r{/\*[^*]*(?:\*(?!/)[^*]*)*\*/}, "")
      end

      # Rules within others, such as those for a printer or a small screen, are passed over
      #
      # @param css [String]
      # @return [Hash{String => String}] selector => the last display that it is given
      def rules(css)
        depth = 0
        head  = nil
        css.scan(/([^{}]*)([{}])/).each_with_object({}) do |(text, bracket), found|
          if bracket == "{"
            head = text[/[^;]*\z/].strip if depth.zero?
            depth += 1
          else
            note(found, head, text) if depth == 1
            depth = [ depth - 1, 0 ].max
          end
        end
      end

      def note(found, head, text)
        display = display(text)
        head.split(",").each { found[it.strip] = display } if display && !head.start_with?("@")
      end

      # @param rules [Array<Array(String, String)>] selectors, each with a display
      # @return [Array<Nokogiri::XML::Node>]
      def found(page, rules) = rules.flat_map { |selector, _| chosen(page, selector) }

      # @return [Array<Nokogiri::XML::Node>] none for a selector that Nokogiri does not know, such as a:hover
      def chosen(page, selector)
        page.css(selector).to_a
      rescue Nokogiri::SyntaxError, ArgumentError
        []
      end
    end
  end
end
