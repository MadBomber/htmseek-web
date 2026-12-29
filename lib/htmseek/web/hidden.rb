# frozen_string_literal: true

require "strscan"

module Htmseek
  module Web
    # Takes out of a page what its readers do not see, as far as the page itself says so in a
    # simple way: text that only machines find may be meant to give orders to them. It makes such
    # text rarer. It keeps nobody out who wants to hide some
    module Hidden
      # What a style says of being seen. The last one counts
      DISPLAY = /(?:\A|;)\s*display\s*:\s*([\w-]+)/i

      # Letters read of the page's own style sheets
      LONGEST = 200_000

      # The selectors that are looked at: p, .low, #x, p.low and p#x. Any other could cost
      # more time than there is, and is passed over
      SIMPLE = /\A(?:[a-z][a-z0-9-]*)?(?:[.#][\w-]+)?\z/i

      # Several names of one element, such as .tab.open. Such a rule may only show: the last name counts
      SEVERAL = /\A[\w-]*(?:[.#][\w-]+)*([.#][\w-]+)\z/

      module_function

      # @param tree [Tree]
      # @return [Tree]
      def without(tree)
        rules = rules(sheet(tree))
        tree.without { |element| element.name != "body" && hidden?(element, rules) }
      end

      # @param element [Tree::Element]
      # @param rules [Hash{String => String}] selector => display
      def hidden?(element, rules)
        return true if element["hidden"] || element["aria-hidden"].to_s.strip.casecmp?("true")

        own = display(element["style"])
        own ? own == "none" : ruled(element, rules).uniq == [ "none" ]
      end

      # @return [Array<String>] what the rules say that count most: those for its id, for its classes, or for its name
      def ruled(element, rules)
        return [] if rules.empty?

        name  = element.name
        marks = [ [ *element["id"]&.then { "##{it}" } ], element.classes.map { ".#{it}" } ].map { |own| own + own.map { "#{name}#{it}" } }
        [ *marks, [ name ] ].lazy.map { rules.values_at(*it).compact }.find(&:any?) || []
      end

      # @param style [String, nil] such as "color: red; display: none"
      # @return [String, nil]
      def display(style) = (plain(style[0, LONGEST]).scan(DISPLAY).last&.first&.downcase if style)

      # @return [String] the style sheets that count on a screen
      def sheet(tree)
        sheets = tree.elements.select { it.name == "style" && it["media"].to_s.strip.match?(/\A(?:all|screen)?\z/i) }
        plain(sheets.map(&:text).join("\n")[0, LONGEST])
      end

      # @param css [String]
      # @return [String] without its comments
      def plain(css)
        kept    = +""
        scanner = StringScanner.new(css)
        while (text = scanner.scan_until(%r{/\*}))
          kept << text.delete_suffix("/*")
          scanner.skip_until(%r{\*/}) || scanner.terminate
        end
        kept << scanner.rest
      end

      # Rules within others, such as those for a printer or a small screen, are passed over
      #
      # @param css [String]
      # @return [Hash{String => String}] simple selector => the last display that it is given
      def rules(css)
        depth = 0
        head  = nil
        css.split(/([{}])/).each_slice(2).with_object({}) do |(text, bracket), found|
          if bracket == "{"
            head = text.rpartition(";").last.strip if depth.zero?
            depth += 1
          elsif bracket
            note(found, head, text) if depth == 1
            depth = [ depth - 1, 0 ].max
          end
        end
      end

      def note(found, head, text)
        display = display(text)
        return if display.nil? || head.start_with?("@")

        head.split(",").map(&:strip).each do |selector|
          known = selector.match?(SIMPLE) ? selector : (selector[SEVERAL, 1] unless display == "none")
          found[known.sub(/\A[a-z0-9-]+/i, &:downcase)] = display if known
        end
      end
    end
  end
end
