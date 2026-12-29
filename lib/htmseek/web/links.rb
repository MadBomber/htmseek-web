# frozen_string_literal: true

module Htmseek
  module Web
    # The links of a page
    class Links
      # Links that are followed from one page, and letters of a link: a longer one is none
      MOST = 2_000

      # @param page [Tree]
      # @param address [String]
      def initialize(page, address)
        @page    = page
        @address = address
      end

      # @return [Array<String>] addresses, each once; those that the page asks not to follow are left out
      def to_a
        named = @page.named("base").find { it["href"] }
        base  = (Address.tidy(named["href"], @address) if named) || @address
        hrefs.first(MOST).filter_map { Address.tidy(it, base) }.uniq
      end

      # @return [Boolean] whether there are more than are followed
      def more? = hrefs.size > MOST

      private

      def hrefs = @hrefs ||= @page.named("a").reject { it["rel"].to_s.match?(/\bnofollow\b/i) }.filter_map { it["href"] }.reject { it.start_with?("#") || it.length > MOST }
    end
  end
end
